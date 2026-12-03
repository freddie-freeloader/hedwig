import { describe, expect, it } from 'vitest'
import { createSignalingEnvelope, parseSignalingEnvelope } from '../src/signaling.ts'
import {
  buildShareUrl,
  decodeShareToken,
  encodeShareToken,
  parseShareHash,
  qrForUrl,
  readShareText,
} from '../src/shareLink.ts'

const sdp = {
  type: 'offer' as RTCSdpType,
  sdp: 'v=0\r\no=- 1 2 IN IP4 127.0.0.1\r\ns=-\r\nt=0 0\r\nm=application 9 UDP/DTLS/SCTP webrtc-datachannel\r\n',
}

describe('share links', () => {
  it('round-trips a signaling envelope without changing it', async () => {
    const envelope = JSON.stringify(createSignalingEnvelope('offer', sdp, 1_000))
    const token = await encodeShareToken(envelope)
    const restored = await decodeShareToken(token)
    expect(restored).toBe(envelope)
    expect(parseSignalingEnvelope(restored, 'offer', 2_000)).toEqual(sdp)
  })

  it('builds a pages link under the repository base path', async () => {
    const token = await encodeShareToken('{"type":"offer"}')
    const url = buildShareUrl('https://freddie-freeloader.github.io', '/hedwig/', 'invitation', token)
    expect(url.startsWith('https://freddie-freeloader.github.io/hedwig/#i.')).toBe(true)
    expect(parseShareHash(url)).toEqual({ kind: 'invitation', token })
  })

  it('builds a local answer link at the site root', async () => {
    const token = await encodeShareToken('{"type":"answer"}')
    const url = buildShareUrl('http://127.0.0.1:4731', '/', 'answer', token)
    expect(url).toBe(`http://127.0.0.1:4731/#a.${token}`)
    expect(await readShareText(url)).toEqual({ kind: 'answer', envelope: '{"type":"answer"}' })
  })

  it('ignores ordinary desk hashes', () => {
    expect(parseShareHash('http://127.0.0.1:4731/#pair')).toBeNull()
    expect(parseShareHash('http://127.0.0.1:4731/#inbox')).toBeNull()
    expect(parseShareHash('http://127.0.0.1:4731/hedwig/#write')).toBeNull()
  })

  it('reads a link whose hash was percent-encoded', async () => {
    const token = await encodeShareToken('{"type":"offer","sdp":"x"}')
    const encoded = `https://example.test/hedwig/%23i.${token}`
    expect(await readShareText(encoded)).toEqual({
      kind: 'invitation',
      envelope: '{"type":"offer","sdp":"x"}',
    })
  })

  it('rejects a token that is not a share link', async () => {
    await expect(readShareText('{"type":"offer"}')).rejects.toThrow('unreadable')
    await expect(decodeShareToken('@@@')).rejects.toThrow('unreadable')
  })

  it('draws a cream code for a link', async () => {
    const url = buildShareUrl('https://freddie-freeloader.github.io', '/hedwig/', 'invitation', 'abc')
    const qr = await qrForUrl(url)
    expect(qr.startsWith('data:image/svg+xml')).toBe(true)
    expect(decodeURIComponent(qr)).toContain('#f6f1e6')
  })
})
