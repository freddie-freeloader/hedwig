import { expect, test, type Page } from '@playwright/test'

async function openDesk(page: Page) {
  await page.goto('/')
  await expect(page.locator('h1')).toBeVisible({ timeout: 15_000 })
  if (await page.getByRole('heading', { name: 'Welcome', exact: true }).isVisible()) {
    await page.getByLabel('Your name').fill('Ada')
    await page.getByRole('button', { name: 'Open my desk' }).click()
    await expect(page.getByRole('heading', { level: 1, name: /Ada/ })).toBeVisible()
  }
}

async function offerInstall(page: Page, outcome: 'accepted' | 'dismissed') {
  await page.evaluate((choice) => {
    const event = new Event('beforeinstallprompt', { cancelable: true })
    Object.defineProperty(event, 'prompt', { value: () => Promise.resolve() })
    Object.defineProperty(event, 'userChoice', { value: Promise.resolve({ outcome: choice }) })
    window.dispatchEvent(event)
  }, outcome)
}

test('says what still needs a connection, and still lets you write', async ({ page }) => {
  await openDesk(page)
  await page.evaluate(() => {
    localStorage.setItem(
      'hedwig-drafts',
      JSON.stringify([
        {
          recipient: 'owl1friendfriendfriend',
          subject: 'A kept draft',
          body: 'Still on this desk.',
          releaseHours: '24',
          releaseSeconds: '0',
          releaseChoice: 'tomorrow',
        },
      ]),
    )
    localStorage.setItem(
      'hedwig-opened',
      JSON.stringify([
        {
          id: 'kept-letter',
          from: 'Sam',
          subject: 'A letter already here',
          body: 'This one was already on the desk.',
          releaseRound: 1,
          sentAt: '2026-06-01T12:00:00.000Z',
          receivedAt: '2026-06-01T12:00:00.000Z',
        },
      ]),
    )
    localStorage.setItem(
      'hedwig-sealed',
      JSON.stringify([
        JSON.stringify({
          from: 'owl1friendfriendfriend',
          releaseRound: 9_999_999,
          receivedAt: '2026-06-01T12:00:00.000Z',
          envelopeId: 'sealed-one',
        }),
      ]),
    )
  })
  await page.reload()
  await expect(page.getByRole('heading', { level: 1, name: /Ada/ })).toBeVisible()
  await page.context().setOffline(true)
  await expect(page.getByTestId('offline-note')).toContainText('You are offline')

  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await expect(page.getByText('Sealing it for its day needs a connection.')).toBeVisible()
  await expect(page.getByLabel('Subject')).toHaveValue('A kept draft')
  await page.getByLabel('The letter').fill('Written while the desk is offline.')
  await page.getByRole('button', { name: 'Save draft' }).click()
  await expect(page.getByRole('status')).toContainText('Saved')
  const draft = await page.evaluate(() => localStorage.getItem('hedwig-drafts'))
  expect(draft).toContain('Written while the desk is offline.')

  await page.getByLabel('Their address').fill('owl1friendfriendfriend')
  await page.getByRole('button', { name: 'Seal & send' }).click()
  await expect(page.getByRole('status')).toContainText('Sealing needs a connection')
  await expect(page.getByText(/Failed to fetch|Could not prepare/)).toHaveCount(0)

  await page.getByRole('button', { name: 'Inbox', exact: true }).click()
  await expect(page.getByText('Opening a seal needs a connection')).toBeVisible()
  await expect(page.getByRole('heading', { name: 'A letter already here' })).toBeVisible()
  await expect(page.getByText('This one was already on the desk.')).toBeVisible()
  await page.getByRole('button', { name: 'Open', exact: true }).click()
  await expect(page.getByRole('status')).toContainText('Opening the seal needs a connection')
  await expect(page.getByText(/Failed to fetch|Could not open letter/)).toHaveCount(0)

  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  await page.getByRole('button', { name: 'Invite a friend' }).click()
  await page.getByRole('button', { name: 'Create an invitation' }).click()
  await expect(page.getByRole('status')).toContainText('Reaching your friend needs a connection')
})

test('an install hint can be declined for good', async ({ page }) => {
  await openDesk(page)
  await offerInstall(page, 'dismissed')
  const hint = page.getByTestId('install-hint')
  await expect(hint).toContainText('Only if you want it')
  await hint.getByRole('button', { name: 'No thanks' }).click()
  await expect(hint).toHaveCount(0)
  await expect.poll(async () => page.evaluate(() => localStorage.getItem('ophelia-rosemaries-install-dismissed'))).toBe('1')
  await page.reload()
  await expect(page.getByRole('heading', { level: 1, name: /Ada/ })).toBeVisible()
  await offerInstall(page, 'dismissed')
  await expect(page.getByTestId('install-hint')).toHaveCount(0)
})

test('Add uses the install offer once', async ({ page }) => {
  await openDesk(page)
  await offerInstall(page, 'dismissed')
  const hint = page.getByTestId('install-hint')
  await hint.getByRole('button', { name: 'Add', exact: true }).click()
  await expect(hint).toHaveCount(0)
  await expect.poll(async () => page.evaluate(() => localStorage.getItem('ophelia-rosemaries-install-dismissed'))).toBeNull()
  await offerInstall(page, 'accepted')
  await expect(page.getByTestId('install-hint')).toBeVisible()
})
