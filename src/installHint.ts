const DISMISS_KEY = 'ophelia-rosemaries-install-dismissed'

interface InstallOffer {
  prompt: () => Promise<void>
  choice: () => Promise<string>
}

interface InstallPorts {
  installOffered: { send: (payload: null) => void }
  installAccepted: { send: (payload: null) => void }
  acceptInstall: { subscribe: (callback: () => void) => void }
  dismissInstall: { subscribe: (callback: () => void) => void }
}

export function installWasDismissed(): boolean {
  try {
    return localStorage.getItem(DISMISS_KEY) === '1'
  } catch {
    return true
  }
}

function rememberDismiss(): void {
  try {
    localStorage.setItem(DISMISS_KEY, '1')
  } catch {
    // The hint still closes for this visit.
  }
}

function runningInstalled(): boolean {
  if (window.matchMedia('(display-mode: standalone)').matches) return true
  const standalone: unknown = Reflect.get(navigator, 'standalone')
  return standalone === true
}

function offerFrom(event: Event): InstallOffer | null {
  const prompt: unknown = Reflect.get(event, 'prompt')
  if (typeof prompt !== 'function') return null
  return {
    prompt: () => {
      const result: unknown = Reflect.apply(prompt, event, [])
      return result instanceof Promise ? result.then(() => undefined) : Promise.resolve()
    },
    choice: () => choiceOf(event),
  }
}

function choiceOf(event: Event): Promise<string> {
  const choice: unknown = Reflect.get(event, 'userChoice')
  if (!(choice instanceof Promise)) return Promise.resolve('')
  return choice.then((value: unknown) => {
    if (typeof value !== 'object' || value === null) return ''
    const outcome: unknown = Reflect.get(value, 'outcome')
    return typeof outcome === 'string' ? outcome : ''
  })
}

/** Shows Elm the browser install offer. "No thanks" is remembered. Add uses the offer once. */
export function mountInstallHint(ports: InstallPorts): void {
  let current: InstallOffer | null = null

  window.addEventListener('beforeinstallprompt', (event) => {
    if (installWasDismissed() || runningInstalled()) {
      event.preventDefault()
      return
    }
    const next = offerFrom(event)
    if (!next) return
    event.preventDefault()
    current = next
    ports.installOffered.send(null)
  })

  ports.acceptInstall.subscribe(() => {
    const offer = current
    current = null
    if (!offer) return
    void offer
      .prompt()
      .then(() => offer.choice())
      .then((outcome) => {
        if (outcome === 'accepted') {
          rememberDismiss()
          ports.installAccepted.send(null)
        }
      })
      .catch(() => {
        // The browser dialog opens once. A later offer can show the hint again.
      })
  })

  ports.dismissInstall.subscribe(() => {
    current = null
    rememberDismiss()
  })
}
