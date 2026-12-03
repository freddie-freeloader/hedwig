import QRCode from 'qrcode'
import { decodeBase64Url, encodeBase64Url } from './crypto/bytes.ts'

/** A share link carries the same signaling text a person would otherwise paste. */

export type ShareKind = 'invitation' | 'answer'

const MAX_TOKEN_LENGTH = 12_000
const MAX_ENVELOPE_LENGTH = 100_000

type SharePorts = {
  requestShareLink: { subscribe: (callback: (payload: unknown) => void) => void }
  shareLinkReady: { send: (payload: unknown) => void }
  decodeShareText: { subscribe: (callback: (payload: unknown) => void) => void }
  shareTextDecoded: { send: (payload: unknown) => void }
  shareWithFriend: { subscribe: (callback: (payload: string) => void) => void }
}

export function attachSharePorts(ports: SharePorts, href: string, origin: string, basePath: string): void {
  ports.requestShareLink.subscribe((payload) => {
    const request = readShareRequest(payload)
    if (!request) {
      ports.shareLinkReady.send({ kind: '', envelope: '', url: '', qr: '' })
      return
    }
    void publishShareLink(ports, origin, basePath, request.kind, request.envelope)
  })

  ports.decodeShareText.subscribe((payload) => {
    const request = readDecodeRequest(payload)
    if (!request) return
    void publishDecodedShare(ports, request.id, request.text)
  })

  ports.shareWithFriend.subscribe((url) => {
    if (!url || typeof navigator.share !== 'function') return
    void navigator.share({ title: "Ophelia's Rosemaries", url }).catch(() => undefined)
  })

  if (parseShareHash(href)) {
    queueMicrotask(() => {
      // Elm's first prefill uses id 1. A later request replaces it.
      void publishDecodedShare(ports, 1, href)
    })
  }
}

export async function encodeShareToken(envelopeJson: string): Promise<string> {
  const compressed = await gzip(new TextEncoder().encode(envelopeJson))
  return encodeBase64Url(compressed)
}

export async function decodeShareToken(token: string): Promise<string> {
  if (token.length === 0 || token.length > MAX_TOKEN_LENGTH) throw new Error('unreadable')
  const bytes = decodeBase64Url(token)
  if (!bytes || bytes.length === 0 || bytes.length > MAX_TOKEN_LENGTH) throw new Error('unreadable')
  const inflated = await gunzipLimited(bytes, MAX_ENVELOPE_LENGTH)
  const text = new TextDecoder().decode(inflated)
  if (!text.startsWith('{')) throw new Error('unreadable')
  return text
}

export function buildShareUrl(origin: string, basePath: string, kind: ShareKind, token: string): string {
  const originClean = origin.replace(/\/$/, '')
  const withSlash = basePath.endsWith('/') ? basePath : `${basePath}/`
  const base = withSlash.startsWith('/') ? withSlash : `/${withSlash}`
  const mark = kind === 'invitation' ? 'i' : 'a'
  return `${originClean}${base}#${mark}.${token}`
}

export function parseShareHash(location: string): { kind: ShareKind; token: string } | null {
  const match = /#([ia])\.([A-Za-z0-9_-]+)/.exec(relaxHash(location))
  const mark = match?.[1]
  const token = match?.[2]
  if ((mark !== 'i' && mark !== 'a') || !token) return null
  const kind: ShareKind = mark === 'i' ? 'invitation' : 'answer'
  return { kind, token }
}

export async function readShareText(value: string): Promise<{ kind: ShareKind; envelope: string }> {
  const parsed = parseShareHash(value)
  if (!parsed) throw new Error('unreadable')
  const envelope = await decodeShareToken(parsed.token)
  return { kind: parsed.kind, envelope }
}

export async function qrForUrl(url: string): Promise<string> {
  const svg = await QRCode.toString(url, {
    type: 'svg',
    errorCorrectionLevel: 'L',
    margin: 1,
    color: { dark: '#1c2820', light: '#f6f1e6' },
  })
  return `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`
}

function readShareRequest(payload: unknown): { kind: ShareKind; envelope: string } | null {
  if (!isRecord(payload)) return null
  const kind = payload.kind
  const envelope = payload.envelope
  if ((kind !== 'invitation' && kind !== 'answer') || typeof envelope !== 'string' || envelope === '') {
    return null
  }
  return { kind, envelope }
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null
}

function readDecodeRequest(payload: unknown): { id: number; text: string } | null {
  if (!isRecord(payload)) return null
  const id = payload.id
  const text = payload.text
  if (typeof id !== 'number' || !Number.isInteger(id) || typeof text !== 'string') return null
  return { id, text }
}

async function publishShareLink(
  ports: SharePorts,
  origin: string,
  basePath: string,
  kind: ShareKind,
  envelope: string,
): Promise<void> {
  try {
    const token = await encodeShareToken(envelope)
    const url = buildShareUrl(origin, basePath, kind, token)
    let qr = ''
    try {
      qr = await qrForUrl(url)
    } catch {
      qr = ''
    }
    ports.shareLinkReady.send({ kind, envelope, url, qr })
  } catch {
    ports.shareLinkReady.send({ kind, envelope, url: '', qr: '' })
  }
}

async function publishDecodedShare(ports: SharePorts, id: number, value: string): Promise<void> {
  try {
    const found = await readShareText(value)
    ports.shareTextDecoded.send({ id, ok: true, kind: found.kind, envelope: found.envelope })
  } catch {
    ports.shareTextDecoded.send({ id, ok: false, kind: '', envelope: '' })
  }
}

function relaxHash(value: string): string {
  try {
    return decodeURIComponent(value)
  } catch {
    return value
  }
}

async function gzip(bytes: Uint8Array): Promise<Uint8Array> {
  const stream = new Blob([bytesToBuffer(bytes)]).stream().pipeThrough(new CompressionStream('gzip'))
  return new Uint8Array(await new Response(stream).arrayBuffer())
}

async function gunzipLimited(bytes: Uint8Array, maxLength: number): Promise<Uint8Array> {
  const stream = new Blob([bytesToBuffer(bytes)]).stream().pipeThrough(new DecompressionStream('gzip'))
  const reader = stream.getReader()
  const chunks: Uint8Array[] = []
  let total = 0
  for (;;) {
    const step = await reader.read()
    if (step.done) break
    const value = step.value
    if (!value) continue
    total += value.length
    if (total > maxLength) {
      await reader.cancel()
      throw new Error('unreadable')
    }
    chunks.push(value)
  }
  const out = new Uint8Array(total)
  let offset = 0
  for (const chunk of chunks) {
    out.set(chunk, offset)
    offset += chunk.length
  }
  return out
}

function bytesToBuffer(bytes: Uint8Array): ArrayBuffer {
  const copy = new Uint8Array(bytes.byteLength)
  copy.set(bytes)
  return copy.buffer
}
