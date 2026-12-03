/** Calm sentences for work that still needs a network. Display only. */

export const sealNeedsConnection =
  'Sealing needs a connection, so the letter can wait for its day. Your draft is still here.'

export const openNeedsConnection =
  'Opening the seal needs a connection. The letter stays here, still sealed.'

export const friendNeedsConnection =
  'Reaching your friend needs a connection. You can still write on this desk.'

export const sendNeedsConnection =
  'Sending needs a connection with your friend. The letter is still here.'

export function browserIsOffline(): boolean {
  return typeof navigator !== 'undefined' && navigator.onLine === false
}

/** True when a thrown error is a failed fetch, not a letter or signature problem. */
export function looksLikeNetworkFailure(caught: unknown): boolean {
  if (!(caught instanceof Error)) return false
  return /failed to fetch|networkerror|load failed|offline/i.test(`${caught.name} ${caught.message}`)
}
