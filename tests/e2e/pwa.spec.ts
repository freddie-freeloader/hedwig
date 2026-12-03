import { expect, test, type Page } from '@playwright/test'

async function openDesk(page: Page) {
  await page.goto('./')
  await expect(page.locator('h1')).toBeVisible({ timeout: 15_000 })
  if (await page.getByRole('heading', { name: 'Welcome', exact: true }).isVisible()) {
    await page.getByLabel('Your name').fill('Ada')
    await page.getByRole('button', { name: 'Open my desk' }).click()
    await expect(page.getByRole('heading', { level: 1, name: /Ada/ })).toBeVisible()
  }
}

test('serves the web app manifest and icon files under the pages path', async ({ request }) => {
  const response = await request.get('./manifest.webmanifest')
  expect(response.ok()).toBeTruthy()
  const manifest: unknown = await response.json()
  expect(manifest).toMatchObject({
    name: "Ophelia's Rosemaries",
    short_name: 'Rosemaries',
    start_url: './',
    scope: './',
    display: 'standalone',
    background_color: '#f6f1e6',
    theme_color: '#141c18',
  })
  if (typeof manifest !== 'object' || manifest === null || !('icons' in manifest)) {
    throw new Error('manifest icons missing')
  }
  const icons: unknown = manifest.icons
  expect(Array.isArray(icons)).toBe(true)
  if (!Array.isArray(icons)) return
  expect(icons.length).toBeGreaterThanOrEqual(3)
  for (const icon of icons) {
    if (typeof icon !== 'object' || icon === null || !('src' in icon) || typeof icon.src !== 'string') {
      throw new Error('icon src missing')
    }
    const src = icon.src.startsWith('./') ? icon.src.slice(2) : icon.src
    const iconResponse = await request.get(src)
    expect(iconResponse.ok()).toBeTruthy()
  }
  const apple = await request.get('apple-touch-icon.png')
  expect(apple.ok()).toBeTruthy()
})

test('serves a service worker that does not touch stored letters', async ({ request }) => {
  const response = await request.get('sw.js')
  expect(response.ok()).toBeTruthy()
  const source = await response.text()
  expect(source).not.toContain('localStorage')
  expect(source).not.toContain('hedwig-')
})

test('the desk, a draft, and a stored letter open again with no network', async ({ page }) => {
  test.setTimeout(60_000)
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
  })
  await page.waitForFunction(() => navigator.serviceWorker.ready.then(() => true))
  await page.reload()
  await expect(page.getByRole('heading', { level: 1, name: /Ada/ })).toBeVisible()
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await expect(page.getByLabel('Subject')).toHaveValue('A kept draft')
  await page.context().setOffline(true)
  await page.reload()
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible()
  await expect(page.getByTestId('offline-note')).toContainText('You are offline')
  await page.getByRole('button', { name: 'Write', exact: true }).click()
  await expect(page.getByLabel('Subject')).toHaveValue('A kept draft')
  await page.getByLabel('The letter').fill('Written while the desk is offline.')
  await page.getByRole('button', { name: 'Save draft' }).click()
  await expect(page.getByRole('status')).toContainText('Saved')
  const kept = await page.evaluate(() => localStorage.getItem('hedwig-drafts'))
  expect(kept).toContain('Written while the desk is offline.')
  expect(kept).toContain('A kept draft')
  await page.getByRole('button', { name: 'Inbox', exact: true }).click()
  await expect(page.getByRole('heading', { name: 'A letter already here' })).toBeVisible()
  await expect(page.getByText('This one was already on the desk.')).toBeVisible()
})

test('an invitation link keeps the pages base path', async ({ page }) => {
  test.setTimeout(60_000)
  await openDesk(page)
  await page.getByRole('button', { name: 'Pair', exact: true }).click()
  await page.getByRole('button', { name: 'Invite a friend' }).click()
  await page.getByRole('button', { name: 'Create an invitation' }).click()
  const invitationLink = page.getByLabel('Invitation link')
  await expect.poll(async () => invitationLink.inputValue(), { timeout: 20_000 }).toMatch(/\/hedwig\/#i\./)
  await expect(page.getByRole('img', { name: 'Invitation code' })).toBeVisible()
})
