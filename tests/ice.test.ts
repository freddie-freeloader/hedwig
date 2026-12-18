import { describe, expect, it } from 'vitest'
import { iceConfiguration, iceServers, sdpHasServerReflexive } from '../src/ice.ts'

function urlsOf(server: RTCIceServer): string[] {
  if (typeof server.urls === 'string') return [server.urls]
  return [...server.urls]
}

function hostOf(url: string): string {
  const rest = url.slice('stun:'.length)
  const hostPort = rest.split('?')[0] ?? rest
  const colon = hostPort.lastIndexOf(':')
  return colon === -1 ? hostPort : hostPort.slice(0, colon)
}

describe('ICE servers', () => {
  const urls = iceServers.flatMap(urlsOf)

  it('keeps Google and adds a STUN server from another provider', () => {
    expect(urls).toContain('stun:stun.l.google.com:19302')
    expect(urls).toContain('stun:stun.cloudflare.com:3478')
    const providers = new Set(urls.map((url) => hostOf(url).split('.').slice(-2).join('.')))
    expect(providers.size).toBeGreaterThan(1)
  })

  it('lists a few STUN servers and no TURN relay', () => {
    expect(iceServers.length).toBeGreaterThan(1)
    expect(iceServers.length).toBeLessThanOrEqual(4)
    expect(iceConfiguration.iceServers).toBe(iceServers)
    for (const server of iceServers) {
      expect(server.username).toBeUndefined()
      expect(server.credential).toBeUndefined()
      const serverUrls = urlsOf(server)
      expect(serverUrls).toHaveLength(1)
      for (const url of serverUrls) {
        expect(url.startsWith('stun:')).toBe(true)
        expect(url.startsWith('turn:')).toBe(false)
        expect(url.startsWith('turns:')).toBe(false)
      }
    }
  })

  it('recognises a server-reflexive candidate and ignores host or relay lines', () => {
    expect(sdpHasServerReflexive('a=candidate:1 1 UDP 1685987071 203.0.113.8 45000 typ srflx raddr 10.0.0.2 rport 45000')).toBe(true)
    expect(sdpHasServerReflexive('a=candidate:1 1 UDP 2122252543 10.0.0.2 45000 typ host')).toBe(false)
    expect(sdpHasServerReflexive('a=candidate:1 1 UDP 41885951 203.0.113.9 3478 typ relay raddr 10.0.0.2 rport 45000')).toBe(false)
  })
})
