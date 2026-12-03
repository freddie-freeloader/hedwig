import { describe, expect, it } from 'vitest'
import { looksLikeNetworkFailure } from '../src/offlineNotes.ts'

describe('network failure wording', () => {
  it('recognises a failed fetch', () => {
    expect(looksLikeNetworkFailure(new TypeError('Failed to fetch'))).toBe(true)
    expect(looksLikeNetworkFailure(new Error('NetworkError when attempting to fetch resource.'))).toBe(true)
  })

  it('leaves letter and connection problems alone', () => {
    expect(looksLikeNetworkFailure(new Error('Letter signature is invalid'))).toBe(false)
    expect(looksLikeNetworkFailure(new Error('Unexpected drand chain'))).toBe(false)
    expect(looksLikeNetworkFailure(new Error('This letter is still sealed. It opens on its day.'))).toBe(false)
    expect(looksLikeNetworkFailure(new Error('Connect with your friend before sending.'))).toBe(false)
    expect(looksLikeNetworkFailure('offline')).toBe(false)
  })
})
