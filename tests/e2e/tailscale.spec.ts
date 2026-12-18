import os from 'node:os'
import { expect, test, type Page } from '@playwright/test'
import { appendTailscaleHostCandidates, isTailscaleIpv4 } from '../../src/tailscale.ts'

async function openDesk(page: Page) {
  await page.goto('/')
  await expect(page.locator('h1')).toBeVisible({ timeout: 15_000 })
  if (await page.getByRole('heading', { name: 'Welcome', exact: true }).isVisible()) {
    await page.getByLabel('Your name').fill('Ada')
    await page.getByRole('button', { name: 'Open my desk' }).click()
    await expect(page.getByRole('heading', { level: 1, name: /Ada/ })).toBeVisible()
  }
}

function invitationSdp(invitation: string): string {
  const parsed: unknown = JSON.parse(invitation)
  if (typeof parsed !== 'object' || parsed === null || !('sdp' in parsed)) {
    throw new Error('invitation is not a signaling envelope')
  }
  const description: unknown = parsed.sdp
  if (typeof description !== 'object' || description === null || !('sdp' in description)) {
    throw new Error('invitation is missing sdp')
  }
  const sdp: unknown = description.sdp
  if (typeof sdp !== 'string') throw new Error('invitation sdp is not text')
  return sdp
}

function assignedTailscaleIpv4(): string | null {
  const nets = os.networkInterfaces()
  for (const entries of Object.values(nets)) {
    for (const entry of entries ?? []) {
      if (entry.family === 'IPv4' && isTailscaleIpv4(entry.address)) return entry.address
    }
  }
  return null
}

function onlyRewrittenHosts(sdp: string, address: string): string {
  const added = appendTailscaleHostCandidates(sdp, address)
  return added
    .split(/\r?\n/)
    .filter((line) => {
      if (!line.startsWith('a=candidate:')) return true
      const tokens = line.slice(2).split(/\s+/)
      if (tokens[2]?.toLowerCase() !== 'udp' || tokens[7]?.toLowerCase() !== 'host') return true
      return tokens[4] === address
    })
    .join('\r\n')
}

test('saves an optional Tailscale address and adds it to the invitation', async ({ page }) => {
  await openDesk(page)
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  const field = page.getByLabel('Tailscale address')
  await expect(field).toHaveValue('')
  await field.fill('100.65')
  await expect(page.getByRole('alert')).toHaveCount(0)
  await field.fill('192.168.1.20')
  await expect(page.getByRole('alert')).toContainText('Tailscale')
  await expect.poll(async () => page.evaluate(() => localStorage.getItem('hedwig-tailscale-address'))).toBeNull()

  await field.fill('100.65.1.2')
  await expect(page.getByRole('alert')).toHaveCount(0)
  await expect.poll(async () => page.evaluate(() => localStorage.getItem('hedwig-tailscale-address'))).toBe('100.65.1.2')

  await page.reload()
  await openDesk(page)
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  await expect(page.getByLabel('Tailscale address')).toHaveValue('100.65.1.2')

  await page.getByRole('button', { name: 'Invite a friend' }).click()
  await page.getByRole('button', { name: 'Create an invitation' }).click()
  await expect(page.getByLabel('Invitation link')).not.toHaveValue('', { timeout: 20_000 })
  await page.getByText('If a link is awkward').click()
  const invitation = await page.getByLabel('Invitation text').inputValue()
  const hostLines = invitationSdp(invitation)
    .split(/\r?\n/)
    .filter((line) => line.startsWith('a=candidate:') && line.includes(' udp ') && /\styp host(?:\s|$)/.test(line))
  expect(hostLines.some((line) => line.includes(' 100.65.1.2 '))).toBe(true)
  expect(hostLines.some((line) => !line.includes(' 100.65.1.2 '))).toBe(true)

  await page.getByLabel('Tailscale address').fill('')
  await expect.poll(async () => page.evaluate(() => localStorage.getItem('hedwig-tailscale-address'))).toBeNull()
})

test('still connects when both desks include a Tailscale address', async ({ browser }) => {
  test.setTimeout(60_000)
  const sender = await browser.newContext()
  const recipient = await browser.newContext()
  const senderPage = await sender.newPage()
  const recipientPage = await recipient.newPage()
  await Promise.all([openDesk(senderPage), openDesk(recipientPage)])
  for (const desk of [senderPage, recipientPage]) {
    await desk.getByRole('button', { name: 'Pair', exact: true }).click()
    await desk.getByLabel('Tailscale address').fill('100.65.1.2')
  }
  await senderPage.getByRole('button', { name: 'Invite a friend' }).click()
  await senderPage.getByRole('button', { name: 'Create an invitation' }).click()
  const invitationLink = senderPage.getByLabel('Invitation link')
  await expect.poll(async () => (await invitationLink.inputValue()).length, { timeout: 20_000 }).toBeGreaterThan(20)
  await recipientPage.goto(await invitationLink.inputValue())
  await recipientPage.getByRole('button', { name: 'Join them' }).click()
  const answerLink = recipientPage.getByLabel('Answer link')
  await expect.poll(async () => (await answerLink.inputValue()).length, { timeout: 20_000 }).toBeGreaterThan(20)
  await senderPage.getByRole('button', { name: 'Their answer' }).click()
  await senderPage.getByLabel('Their link or answer').fill(await answerLink.inputValue())
  await senderPage.getByRole('button', { name: 'Connect', exact: true }).click()
  await expect.poll(async () => senderPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')
  await expect.poll(async () => recipientPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')
  if (assignedTailscaleIpv4()) {
    await expect(senderPage.getByTestId('tailscale-path')).toBeVisible()
    await expect(recipientPage.getByTestId('tailscale-path')).toBeVisible()
  }
  await recipient.close()
  await sender.close()
})

test('a browser uses the rewritten Tailscale host candidate when that address is local', async ({ page }) => {
  const address = assignedTailscaleIpv4()
  test.skip(!address, 'No Tailscale-range address is assigned on this machine')
  if (!address) return

  await page.goto('/')
  const gathered = await page.evaluate(async () => {
    const left = new RTCPeerConnection({ iceServers: [] })
    const right = new RTCPeerConnection({ iceServers: [] })
    const channel = left.createDataChannel('post')
    let incoming: RTCDataChannel | null = null
    right.ondatachannel = (event) => {
      incoming = event.channel
    }
    window.__tailscalePeers = { left, right, channel, incoming: () => incoming }
    await left.setLocalDescription(await left.createOffer())
    if (left.iceGatheringState !== 'complete') {
      await new Promise<void>((resolve) => {
        const timer = window.setTimeout(resolve, 4000)
        left.addEventListener('icegatheringstatechange', () => {
          if (left.iceGatheringState === 'complete') {
            window.clearTimeout(timer)
            resolve()
          }
        })
      })
    }
    return left.localDescription?.sdp ?? ''
  })

  const offer = onlyRewrittenHosts(gathered, address)
  expect(offer).toContain(address)
  expect(offer).not.toContain('.local')

  const answerSdp = await page.evaluate(async (remoteOffer) => {
    const peers = window.__tailscalePeers
    if (!peers) throw new Error('peers missing')
    await peers.right.setRemoteDescription({ type: 'offer', sdp: remoteOffer })
    await peers.right.setLocalDescription(await peers.right.createAnswer())
    if (peers.right.iceGatheringState !== 'complete') {
      await new Promise<void>((resolve) => {
        const timer = window.setTimeout(resolve, 4000)
        peers.right.addEventListener('icegatheringstatechange', () => {
          if (peers.right.iceGatheringState === 'complete') {
            window.clearTimeout(timer)
            resolve()
          }
        })
      })
    }
    return peers.right.localDescription?.sdp ?? ''
  }, offer)

  const answer = onlyRewrittenHosts(answerSdp, address)
  const result = await page.evaluate(async (remoteAnswer) => {
    const peers = window.__tailscalePeers
    if (!peers) throw new Error('peers missing')
    await peers.left.setRemoteDescription({ type: 'answer', sdp: remoteAnswer })
    const opened = await new Promise<boolean>((resolve) => {
      const timer = window.setTimeout(() => resolve(false), 6000)
      if (peers.channel.readyState === 'open') {
        window.clearTimeout(timer)
        resolve(true)
        return
      }
      peers.channel.onopen = () => {
        window.clearTimeout(timer)
        resolve(true)
      }
    })
    let payload: string | null = null
    if (opened) {
      payload = await new Promise((resolve) => {
        const timer = window.setTimeout(() => resolve('timeout'), 2000)
        const arm = (): void => {
          const incoming = peers.incoming()
          if (!incoming) {
            window.setTimeout(arm, 20)
            return
          }
          incoming.onmessage = (message) => {
            window.clearTimeout(timer)
            resolve(String(message.data))
          }
          peers.channel.send('rosemary')
        }
        arm()
      })
    }
    const stats = await peers.right.getStats()
    let remoteAddress = ''
    let selected = false
    stats.forEach((report) => {
      if (report.type !== 'transport' || !('selectedCandidatePairId' in report)) return
      const pairId = report.selectedCandidatePairId
      if (typeof pairId !== 'string') return
      const pair = stats.get(pairId)
      if (!pair || !('remoteCandidateId' in pair) || typeof pair.remoteCandidateId !== 'string') return
      const remote = stats.get(pair.remoteCandidateId)
      if (!remote || !('address' in remote) || typeof remote.address !== 'string') return
      remoteAddress = remote.address
      selected = true
    })
    peers.left.close()
    peers.right.close()
    return { opened, payload, remoteAddress, selected }
  }, answer)

  expect(result.opened).toBe(true)
  expect(result.payload).toBe('rosemary')
  expect(result.selected).toBe(true)
  expect(result.remoteAddress).toBe(address)
})

declare global {
  interface Window {
    __tailscalePeers?: {
      left: RTCPeerConnection
      right: RTCPeerConnection
      channel: RTCDataChannel
      incoming: () => RTCDataChannel | null
    }
  }
}
