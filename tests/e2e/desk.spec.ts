import { expect, test, type Page } from '@playwright/test'
import { reassembleTransfer, splitTransfer } from '../../src/transfer.ts'

async function openDesk(page: Page, path = '/') {
  await page.goto(path)
  await expect(page.locator('h1')).toBeVisible({ timeout: 15_000 })
  if (await page.getByRole('heading', { name: 'Welcome', exact: true }).isVisible()) {
    await page.getByLabel('Your name').fill('Ada')
    await page.getByRole('button', { name: 'Open my desk' }).click()
    await expect(page.getByRole('heading', { level: 1, name: /Ada/ })).toBeVisible()
  }
}

async function openMore(page: Page, name: RegExp | string) {
  const more = page.getByRole('button', { name: 'More' })
  if (await more.isVisible()) {
    await more.click()
  }
  await page.getByRole('button', { name }).click()
}

test('explains the desk and asks for a name on a first visit', async ({ page }) => {
  await page.goto('/')
  await expect(page.getByRole('heading', { name: 'Welcome', exact: true })).toBeVisible()
  await expect(page.getByText('It stays closed until that day arrives.')).toBeVisible()
  await page.getByRole('button', { name: 'Open my desk' }).click()
  await expect(page.getByText('Tell your friend what to call you.')).toBeVisible()
  await page.getByLabel('Your name').fill('Ada')
  await page.getByRole('button', { name: 'Open my desk' }).click()
  await expect(page.getByRole('heading', { level: 1, name: /Ada/ })).toBeVisible()
  await expect(page.getByText('Nothing is sealed right now.')).toBeVisible()
  await expect(page.getByRole('button', { name: 'Write a letter' })).toBeVisible()
})

test('follows the section hash from the mobile tab bar', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await openDesk(page)
  const nav = page.getByRole('navigation', { name: 'Sections' })
  await expect(nav.getByRole('button', { name: 'Desk', exact: true })).toHaveAttribute('aria-current', 'page')
  await nav.getByRole('button', { name: 'Write', exact: true }).click()
  await expect(page).toHaveURL(/#write/)
  await expect(nav.getByRole('button', { name: 'Write', exact: true })).toHaveAttribute('aria-current', 'page')
  await expect(page.getByRole('heading', { name: 'Write a letter' })).toBeVisible()
})

test('loads the dark desk and shows your letter address', async ({ page }) => {
  await openDesk(page)
  await expect(page.getByRole('heading', { level: 1 })).toContainText('Ada')
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark')
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  await expect(page.getByText('Your letter address')).toBeVisible()
  await expect(page.getByText(/^owl1[A-Za-z0-9_-]+$/).first()).toBeVisible()
})

test('opens the FAQ and toggles to light mode', async ({ page }) => {
  await openDesk(page)
  await openMore(page, 'Help')
  await expect(page.getByRole('heading', { name: 'How letters open' })).toBeVisible()
  await page.getByText('How do I invite a friend?').click()
  await expect(page.getByText('creates an invitation', { exact: false })).toBeVisible()

  await page.getByRole('button', { name: 'Return to desk' }).click()
  await page.getByRole('button', { name: 'Light' }).click()
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'light')
})

test('hides the one second release outside dev mode', async ({ page }) => {
  await openDesk(page)
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await expect(page.getByRole('button', { name: '1 second (test)' })).toHaveCount(0)
})

test('keeps tomorrow morning at 08:00 across the spring change', async ({ browser }) => {
  const context = await browser.newContext({ timezoneId: 'America/New_York' })
  const page = await context.newPage()
  await page.clock.install({ time: new Date('2026-03-07T17:00:00.000Z') })
  await openDesk(page)
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await expect(page.getByText('Opens Sunday 8 March 2026 at 08:00.')).toBeVisible()
  await context.close()
})

test('keeps the chosen morning at 08:00 across the fall change', async ({ browser }) => {
  const context = await browser.newContext({ timezoneId: 'America/New_York' })
  const page = await context.newPage()
  await page.clock.install({ time: new Date('2026-10-31T16:00:00.000Z') })
  await openDesk(page)
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await expect(page.getByText('Opens Sunday 1 November 2026 at 08:00.')).toBeVisible()
  await context.close()
})

test('offers the 1-second test release preset in dev mode', async ({ page }) => {
  await openDesk(page, '/?dev=1')
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await page.getByRole('button', { name: '1 second (test)' }).click()
  await expect(page.getByRole('button', { name: '1 second (test)' })).toHaveAttribute('aria-pressed', 'true')
})

test('saves and restores a draft across reload', async ({ page }) => {
  await openDesk(page)
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await page.getByLabel('Subject').fill('Test subject')
  await page.getByLabel('The letter').fill('Test draft body')
  await page.getByRole('button', { name: 'Save draft' }).click()
  await expect(page.getByRole('status')).toContainText('Saved')
  await page.reload()
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible()
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await expect(page.getByLabel('Subject')).toHaveValue('Test subject')
  await expect(page.getByLabel('The letter')).toHaveValue('Test draft body')
})

test('creates an identity backup', async ({ page }) => {
  await openDesk(page)
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  await page.getByRole('button', { name: 'Create backup' }).click()
  await expect(page.getByText('Your backup is ready')).toBeVisible()
  await expect(page.locator('textarea[rows="4"]').first()).not.toHaveValue('')
})

test('shows a field error instead of a pre-genesis drand error', async ({ page }) => {
  await openDesk(page)
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await page.getByRole('button', { name: 'Seal & send' }).click()
  await expect(page.getByText("Add your friend's letter address.", { exact: true })).toBeVisible()
  await expect(page.getByText(/Cannot request a round before the genesis time/)).toHaveCount(0)
})

test('shows and retries a failed outbox item', async ({ page }) => {
  await openDesk(page, '/?dev=1')
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  const address = await page.getByText(/^owl1[A-Za-z0-9_-]+$/).first().textContent()
  if (!address) throw new Error('Letter address was not rendered')
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await page.getByLabel('Their address').fill(address)
  await page.getByLabel('Subject').fill('Outbox test')
  await page.getByLabel('The letter').fill('This letter is waiting for a peer.')
  await page.getByRole('button', { name: '1 second (test)' }).click()
  await page.getByRole('button', { name: 'Seal & send' }).click()
  await openMore(page, /^Outbox/)
  await expect(page.getByText('Outbox test')).toBeVisible()
  await expect(page.getByText('Not delivered', { exact: true })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Retry' })).toBeVisible()
})

test('opens the dedicated outbox page', async ({ page }) => {
  await openDesk(page)
  await openMore(page, /^Outbox/)
  await expect(page.getByRole('heading', { name: 'Outbox', exact: true })).toBeVisible()
  await expect(page.getByText('Letters stay here until they reach your friend.')).toBeVisible()
})

test('splits the desk into focused sections', async ({ page }) => {
  await openDesk(page)
  await expect(page.getByRole('button', { name: 'Pair', exact: true })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Write', exact: true })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Inbox', exact: true })).toBeVisible()
  const more = page.getByRole('button', { name: 'More' })
  if (await more.isVisible()) {
    await more.click()
  }
  await expect(page.getByRole('button', { name: /^Outbox/ })).toBeVisible()
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await expect(page.getByRole('heading', { name: 'Write a letter' })).toBeVisible()
})

test('keeps a full copy in Sent after preparing a letter', async ({ page }) => {
  await openDesk(page, '/?dev=1')
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  const address = await page.getByText(/^owl1[A-Za-z0-9_-]+$/).first().textContent()
  if (!address) throw new Error('Letter address was not rendered')
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await page.getByLabel('Their address').fill(address)
  await page.getByLabel('Subject').fill('A preserved copy')
  await page.getByLabel('The letter').fill('This full text should remain in Sent.')
  await page.getByRole('button', { name: '1 second (test)' }).click()
  await page.getByRole('button', { name: 'Seal & send' }).click()
  await openMore(page, /^Sent/)
  await expect(page.getByRole('heading', { name: 'A preserved copy' })).toBeVisible()
  await expect(page.getByText('This full text should remain in Sent.')).toBeVisible()
  await page.reload()
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible()
  await openMore(page, /^Sent/)
  await expect(page.getByText('This full text should remain in Sent.')).toBeVisible()
})

test('connects two browser contexts with an invitation link and an answer link', async ({ browser }) => {
  test.setTimeout(60_000)
  const sender = await browser.newContext()
  const recipient = await browser.newContext()
  const senderPage = await sender.newPage()
  const recipientPage = await recipient.newPage()

  await Promise.all([openDesk(senderPage), openDesk(recipientPage)])
  await senderPage.getByRole('button', { name: 'Pair', exact: true }).click()
  await senderPage.getByRole('button', { name: 'Invite a friend' }).click()
  await senderPage.getByRole('button', { name: 'Create an invitation' }).click()

  const invitationLink = senderPage.getByLabel('Invitation link')
  await expect.poll(async () => (await invitationLink.inputValue()).length, { timeout: 20_000 }).toBeGreaterThan(20)
  const invitationUrl = await invitationLink.inputValue()
  expect(invitationUrl).toMatch(/^http:\/\/127\.0\.0\.1:4731\/#i\./)
  await expect(senderPage.getByRole('img', { name: 'Invitation code' })).toBeVisible()
  await senderPage.getByRole('button', { name: 'Copy link', exact: true }).click()
  await expect(senderPage.getByRole('status')).toContainText('Link copied')

  await senderPage.getByRole('button', { name: 'Desk', exact: true }).click()
  await senderPage.getByRole('button', { name: 'Pair', exact: true }).click()
  await expect(senderPage.getByLabel('Invitation link')).toHaveValue(invitationUrl)

  await recipientPage.goto(invitationUrl)
  await expect(recipientPage.getByRole('heading', { name: 'A friend invited you' })).toBeVisible()
  await expect(recipientPage.getByText('does not send a letter')).toBeVisible()
  await recipientPage.getByRole('button', { name: 'Join them' }).click()

  const answerLink = recipientPage.getByLabel('Answer link')
  await expect.poll(async () => (await answerLink.inputValue()).length, { timeout: 20_000 }).toBeGreaterThan(20)
  const answerUrl = await answerLink.inputValue()
  expect(answerUrl).toMatch(/^http:\/\/127\.0\.0\.1:4731\/#a\./)
  await expect(recipientPage.getByRole('img', { name: 'Answer code' })).toBeVisible()

  await senderPage.getByRole('button', { name: 'Their answer' }).click()
  await senderPage.getByLabel('Their link or answer').fill(answerUrl)
  await senderPage.getByRole('button', { name: 'Connect', exact: true }).click()
  await expect.poll(async () => senderPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')
  await expect.poll(async () => recipientPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')
  await expect(senderPage.getByRole('heading', { name: 'You are connected' })).toBeVisible()

  await recipient.close()
  await sender.close()
})

test('still connects when the invitation and answer are pasted as text', async ({ browser }) => {
  test.setTimeout(60_000)
  const sender = await browser.newContext()
  const recipient = await browser.newContext()
  const senderPage = await sender.newPage()
  const recipientPage = await recipient.newPage()

  await Promise.all([openDesk(senderPage), openDesk(recipientPage)])
  await senderPage.getByRole('button', { name: 'Pair', exact: true }).click()
  await recipientPage.getByRole('button', { name: 'Pair', exact: true }).click()
  await senderPage.getByRole('button', { name: 'Invite a friend' }).click()
  await senderPage.getByRole('button', { name: 'Create an invitation' }).click()
  await expect(senderPage.getByLabel('Invitation link')).not.toHaveValue('', { timeout: 20_000 })
  await senderPage.getByText('If a link is awkward').click()
  const invitationText = await senderPage.getByLabel('Invitation text').inputValue()
  expect(invitationText.length).toBeGreaterThan(100)
  await senderPage.getByRole('button', { name: 'Copy invitation text' }).click()
  await expect(senderPage.getByRole('status')).toContainText('Invitation copied')

  await recipientPage.getByRole('button', { name: 'Join a friend' }).click()
  await recipientPage.getByLabel('Their link or invitation').fill(invitationText)
  await recipientPage.getByRole('button', { name: 'Create an answer' }).click()
  await expect(recipientPage.getByLabel('Answer link')).not.toHaveValue('', { timeout: 20_000 })
  await recipientPage.getByText('If a link is awkward').click()
  const answerText = await recipientPage.getByLabel('Answer text').inputValue()
  expect(answerText.length).toBeGreaterThan(100)

  await senderPage.getByRole('button', { name: 'Their answer' }).click()
  await senderPage.getByLabel('Their link or answer').fill(answerText)
  await senderPage.getByRole('button', { name: 'Connect', exact: true }).click()
  await expect.poll(async () => senderPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')
  await expect.poll(async () => recipientPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')

  await recipient.close()
  await sender.close()
})

test('an unfinished answer stays editable', async ({ page }) => {
  await openDesk(page)
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  await page.getByRole('button', { name: 'Invite a friend' }).click()
  await page.getByRole('button', { name: 'Create an invitation' }).click()
  await expect(page.getByLabel('Invitation link')).not.toHaveValue('', { timeout: 20_000 })
  await page.getByRole('button', { name: 'Their answer' }).click()
  const answer = page.getByLabel('Their link or answer')
  await answer.fill('{')
  await expect(answer).toHaveValue('{')
  await answer.fill('{"type":"answer"')
  await expect(answer).toHaveValue('{"type":"answer"')
})

test('an unreadable pairing link stays on the choice', async ({ page }) => {
  await openDesk(page)
  await page.goto('/#a.not-a-real-token')
  await expect(page.getByText('This link could not be read.')).toBeVisible()
  await expect(page.getByRole('button', { name: 'Invite a friend' })).toBeVisible()
})

test('an invitation link waits through the welcome screen', async ({ browser }) => {
  test.setTimeout(60_000)
  const host = await browser.newContext()
  const guest = await browser.newContext()
  const hostPage = await host.newPage()
  const guestPage = await guest.newPage()
  await openDesk(hostPage)
  await hostPage.getByRole('button', { name: 'Pair', exact: true }).click()
  await hostPage.getByRole('button', { name: 'Invite a friend' }).click()
  await hostPage.getByRole('button', { name: 'Create an invitation' }).click()
  const invitationLink = hostPage.getByLabel('Invitation link')
  await expect.poll(async () => (await invitationLink.inputValue()).length, { timeout: 20_000 }).toBeGreaterThan(20)
  const invitationUrl = await invitationLink.inputValue()
  await guestPage.goto(invitationUrl)
  await expect(guestPage.getByRole('heading', { name: 'Welcome', exact: true })).toBeVisible()
  await guestPage.getByLabel('Your name').fill('Bea')
  await guestPage.getByRole('button', { name: 'Open my desk' }).click()
  await expect(guestPage.getByRole('heading', { name: 'A friend invited you' })).toBeVisible()
  await host.close()
  await guest.close()
})

test('offers an accessible confirmation before identity restore', async ({ page }) => {
  await openDesk(page)
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  await page.getByPlaceholder('Paste backup JSON').fill('{}')
  await page.getByRole('button', { name: 'Restore backup' }).click()
  await expect(page.getByRole('dialog', { name: 'Restore this desk?' })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Cancel' })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Confirm' })).toBeVisible()
})

test('clears stale signaling with reset connection', async ({ page }) => {
  await openDesk(page)
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  await page.getByRole('button', { name: 'Reset connection' }).click()
  await expect(page.getByText('Disconnected', { exact: true }).first()).toBeVisible()
})

test('shows ICE diagnostics after creating an invitation', async ({ page }) => {
  await openDesk(page)
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  await page.getByRole('button', { name: 'Invite a friend' }).click()
  await page.getByRole('button', { name: 'Create an invitation' }).click()
  await page.getByRole('button', { name: 'Details' }).click()
  await expect(page.getByText(/ICE candidates|gathering/i).first()).toBeVisible({ timeout: 15_000 })
})

test('archives and restores an outbox item', async ({ page }) => {
  await openDesk(page)
  await page.evaluate(() => {
    localStorage.setItem('hedwig-outbox', JSON.stringify([{
      id: 'AbCdEfGh12345678',
      subject: 'Archive test',
      recipient: 'owl1test',
      status: 'failed',
      envelope: '{}',
      createdAt: new Date().toISOString(),
      error: 'Connect to the peer',
    }]))
  })
  await page.reload()
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible()
  await openMore(page, /^Outbox/)
  await expect(page.getByText('Archive test')).toBeVisible()
  await page.getByRole('button', { name: 'Archive outbox' }).click()
  await expect(page.getByRole('dialog', { name: 'Archive the outbox?' })).toBeVisible()
  await page.getByRole('button', { name: 'Confirm' }).click()
  await expect(page.getByText('Archived: 1')).toBeVisible()
  await expect(page.getByRole('button', { name: 'Restore' })).toBeVisible()
  await page.getByRole('button', { name: 'Restore' }).click()
  await expect(page.getByText('Archive test')).toBeVisible()
})

test('delivers bytes over a real same-page WebRTC data channel', async ({ page }) => {
  await page.goto('/')
  const payload = JSON.stringify({
    v: 1,
    envelopeId: 'AbCdEfGh12345678',
    body: 'x'.repeat(20_000),
  })
  const frames = splitTransfer(payload, 'AbCdEfGh12345678')
  const received = await page.evaluate(async (transferFrames) => {
    const left = new RTCPeerConnection({ iceServers: [] })
    const right = new RTCPeerConnection({ iceServers: [] })
    const receive = new Promise<string[]>((resolve, reject) => {
      const timeout = window.setTimeout(() => reject(new Error('loopback timeout')), 10_000)
      const chunks = new Map<number, string>()
      right.ondatachannel = event => {
        event.channel.onmessage = message => {
          const frame = JSON.parse(String(message.data)) as {
            chunkIndex: number
            chunkCount: number
            payload: string
          }
          chunks.set(frame.chunkIndex, frame.payload)
          if (chunks.size === frame.chunkCount) {
            window.clearTimeout(timeout)
            resolve(Array.from({ length: frame.chunkCount }, (_, index) => chunks.get(index) ?? ''))
          }
        }
      }
    })
    left.onicecandidate = event => {
      if (event.candidate) void right.addIceCandidate(event.candidate)
    }
    right.onicecandidate = event => {
      if (event.candidate) void left.addIceCandidate(event.candidate)
    }
    const channel = left.createDataChannel('hedwig-loopback')
    const offer = await left.createOffer()
    await left.setLocalDescription(offer)
    await right.setRemoteDescription(offer)
    const answer = await right.createAnswer()
    await right.setLocalDescription(answer)
    await left.setRemoteDescription(answer)
    await new Promise<void>(resolve => {
      if (channel.readyState === 'open') {
        resolve()
        return
      }
      channel.onopen = () => resolve()
    })
    for (const frame of transferFrames) channel.send(JSON.stringify(frame))
    const chunks = await receive
    left.close()
    right.close()
    return chunks
  }, frames)
  expect(received.join('')).toBe(payload)

  let session: Parameters<typeof reassembleTransfer>[0] = null
  let result: ReturnType<typeof reassembleTransfer>['result'] = { ok: false, reason: 'missing-chunks' }
  for (const frame of frames) {
    const next = reassembleTransfer(session, frame)
    session = next.session
    result = next.result
  }
  expect(result).toEqual({ ok: true, payload })
})

// TEST-NET-3 (RFC 5737) is not routed. Browsers still query the real STUN
// servers in parallel, so this extra server must not hold up an invitation.
const unreachableStun = `
  const native = window.RTCPeerConnection
  class WrappedPeerConnection extends native {
    constructor(config) {
      const iceServers = [...(config && config.iceServers ? config.iceServers : []), { urls: 'stun:203.0.113.5:19302' }]
      super(Object.assign({}, config, { iceServers }))
    }
  }
  window.RTCPeerConnection = WrappedPeerConnection
`

test('still pairs when one STUN server cannot be reached', async ({ browser }) => {
  test.setTimeout(60_000)
  const sender = await browser.newContext()
  const recipient = await browser.newContext()
  const senderPage = await sender.newPage()
  const recipientPage = await recipient.newPage()
  await senderPage.addInitScript(unreachableStun)
  await recipientPage.addInitScript(unreachableStun)

  await Promise.all([openDesk(senderPage), openDesk(recipientPage)])
  await senderPage.getByRole('button', { name: 'Pair', exact: true }).click()
  await senderPage.getByRole('button', { name: 'Invite a friend' }).click()
  const started = Date.now()
  await senderPage.getByRole('button', { name: 'Create an invitation' }).click()
  const invitationLink = senderPage.getByLabel('Invitation link')
  await expect.poll(async () => (await invitationLink.inputValue()).length, { timeout: 15_000 }).toBeGreaterThan(20)
  expect(Date.now() - started).toBeLessThan(4_500)
  const invitationUrl = await invitationLink.inputValue()

  await recipientPage.goto(invitationUrl)
  await expect(recipientPage.getByRole('heading', { name: 'A friend invited you' })).toBeVisible()
  await recipientPage.getByRole('button', { name: 'Join them' }).click()
  const answerLink = recipientPage.getByLabel('Answer link')
  await expect.poll(async () => (await answerLink.inputValue()).length, { timeout: 15_000 }).toBeGreaterThan(20)
  const answerUrl = await answerLink.inputValue()

  await senderPage.getByRole('button', { name: 'Their answer' }).click()
  await senderPage.getByLabel('Their link or answer').fill(answerUrl)
  await senderPage.getByRole('button', { name: 'Connect', exact: true }).click()
  await expect.poll(async () => senderPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')
  await expect.poll(async () => recipientPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')

  await recipient.close()
  await sender.close()
})

test('pairs two desks and delivers a letter', async ({ browser }) => {
  test.setTimeout(90_000)
  const sender = await browser.newContext()
  const recipient = await browser.newContext()
  const senderPage = await sender.newPage()
  const recipientPage = await recipient.newPage()

  await Promise.all([openDesk(senderPage, '/?dev=1'), openDesk(recipientPage)])
  await recipientPage.getByRole('button', { name: 'Pair', exact: true }).click()
  await expect(recipientPage.locator('.address')).toHaveText(/^owl1/, { timeout: 15_000 })
  const address = (await recipientPage.locator('.address').innerText()).trim()

  await senderPage.getByRole('button', { name: 'Pair', exact: true }).click()
  await senderPage.getByRole('button', { name: 'Invite a friend' }).click()
  await senderPage.getByRole('button', { name: 'Create an invitation' }).click()
  const invitationLink = senderPage.getByLabel('Invitation link')
  await expect.poll(async () => (await invitationLink.inputValue()).length, { timeout: 20_000 }).toBeGreaterThan(20)
  const invitationUrl = await invitationLink.inputValue()

  await recipientPage.goto(invitationUrl)
  await expect(recipientPage.getByRole('heading', { name: 'A friend invited you' })).toBeVisible()
  await recipientPage.getByRole('button', { name: 'Join them' }).click()
  const answerLink = recipientPage.getByLabel('Answer link')
  await expect.poll(async () => (await answerLink.inputValue()).length, { timeout: 20_000 }).toBeGreaterThan(20)
  const answerUrl = await answerLink.inputValue()

  await senderPage.getByRole('button', { name: 'Their answer' }).click()
  await senderPage.getByLabel('Their link or answer').fill(answerUrl)
  await senderPage.getByRole('button', { name: 'Connect', exact: true }).click()
  await expect.poll(async () => senderPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')
  await expect.poll(async () => recipientPage.getByTestId('connection-status').innerText(), { timeout: 30_000 }).toBe('Connected')

  await senderPage.getByRole('button', { name: 'Write', exact: true }).click()
  await senderPage.getByLabel('Their address').fill(address)
  await senderPage.getByLabel('Subject').fill('A sprig of rosemary')
  await senderPage.getByLabel('The letter').fill('This should reach your desk.')
  await senderPage.getByRole('button', { name: '1 second (test)' }).click()
  await senderPage.getByRole('button', { name: 'Seal & send' }).click()
  await expect(senderPage.getByText('Your friend has the letter.')).toBeVisible({ timeout: 45_000 })
  await expect(recipientPage.getByText('A letter arrived. It will open on its day.')).toBeVisible()
  await recipientPage.getByRole('button', { name: 'Inbox', exact: true }).click()
  await expect(recipientPage.getByText('Sealed', { exact: true })).toBeVisible()
  await expect(recipientPage.getByRole('heading', { name: 'From A friend' })).toBeVisible()

  await recipient.close()
  await sender.close()
})
