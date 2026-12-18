import { describe, expect, it } from 'vitest'
import {
  appendTailscaleHostCandidates,
  isTailscaleIpv4,
  parseTailscaleIpv4,
  selectedPairUsesTailscale,
} from '../src/tailscale.ts'

const sdp = [
  'v=0',
  'o=- 1 1 IN IP4 127.0.0.1',
  's=-',
  't=0 0',
  'a=ice-ufrag:abcd',
  'a=ice-pwd:efghijklmnopqrstuvwx',
  'a=candidate:111 1 udp 2113937151 aaaa-bbbb.local 54321 typ host generation 0 network-cost 999',
  'a=candidate:222 1 udp 1677729535 203.0.113.5 54321 typ srflx raddr 0.0.0.0 rport 54321 generation 0',
  'a=candidate:333 1 tcp 1518214911 bbbb.local 9 typ host tcptype active generation 0',
  'a=candidate:444 1 udp 2113932031 172.30.0.2 48000 typ host generation 0',
  'a=end-of-candidates',
  '',
].join('\r\n')

describe('Tailscale addresses', () => {
  it('accepts the CGNAT range Tailscale uses', () => {
    expect(parseTailscaleIpv4('100.64.0.0')).toBe('100.64.0.0')
    expect(parseTailscaleIpv4(' 100.127.255.255 ')).toBe('100.127.255.255')
    expect(isTailscaleIpv4('100.65.1.2')).toBe(true)
  })

  it('rejects other addresses', () => {
    expect(parseTailscaleIpv4('')).toBeNull()
    expect(parseTailscaleIpv4('100.63.255.255')).toBeNull()
    expect(parseTailscaleIpv4('100.128.0.1')).toBeNull()
    expect(parseTailscaleIpv4('192.168.1.20')).toBeNull()
    expect(parseTailscaleIpv4('100.65.1')).toBeNull()
    expect(parseTailscaleIpv4('100.065.1.2')).toBeNull()
    expect(parseTailscaleIpv4('100.65.1.256')).toBeNull()
    expect(parseTailscaleIpv4('not-an-address')).toBeNull()
  })
})

describe('Tailscale host candidates', () => {
  it('leaves the description alone when the address is empty or not Tailscale', () => {
    expect(appendTailscaleHostCandidates(sdp, '')).toBe(sdp)
    expect(appendTailscaleHostCandidates(sdp, '192.168.1.20')).toBe(sdp)
  })

  it('copies udp host candidates onto the Tailscale address and keeps the port', () => {
    const next = appendTailscaleHostCandidates(sdp, '100.65.1.2')
    expect(next).toContain('a=candidate:111 1 udp 2113937151 aaaa-bbbb.local 54321 typ host generation 0 network-cost 999')
    expect(next).toContain('a=candidate:111ts 1 udp 2113937151 100.65.1.2 54321 typ host generation 0 network-cost 999')
    expect(next).toContain('a=candidate:444 1 udp 2113932031 172.30.0.2 48000 typ host generation 0')
    expect(next).toContain('a=candidate:444ts 1 udp 2113932031 100.65.1.2 48000 typ host generation 0')
    expect(next).not.toContain('100.65.1.2 9 ')
    expect(next).toContain('typ srflx')
    const end = next.indexOf('a=end-of-candidates')
    const added = next.indexOf('a=candidate:111ts')
    expect(added).toBeGreaterThan(-1)
    expect(added).toBeLessThan(end)
  })

  it('does not copy a host candidate that already uses the Tailscale address', () => {
    const already = 'a=candidate:555 1 udp 2113937151 100.65.1.2 40000 typ host generation 0\r\n'
    const next = appendTailscaleHostCandidates(already, '100.65.1.2')
    expect(next).toBe(already)
  })
})

describe('selected Tailscale pair', () => {
  it('notices a selected host pair that uses a Tailscale address', () => {
    expect(selectedPairUsesTailscale([
      { id: 'T', type: 'transport', selectedCandidatePairId: 'P' },
      { id: 'P', type: 'candidate-pair', localCandidateId: 'L', remoteCandidateId: 'R' },
      { id: 'L', type: 'local-candidate', address: '', candidateType: 'host' },
      { id: 'R', type: 'remote-candidate', address: '100.65.1.2', candidateType: 'host' },
    ])).toBe(true)
  })

  it('ignores a pair that did not use a Tailscale host address', () => {
    expect(selectedPairUsesTailscale([
      { id: 'T', type: 'transport', selectedCandidatePairId: 'P' },
      { id: 'P', type: 'candidate-pair', localCandidateId: 'L', remoteCandidateId: 'R' },
      { id: 'L', type: 'local-candidate', address: '172.30.0.2', candidateType: 'host' },
      { id: 'R', type: 'remote-candidate', address: '203.0.113.5', candidateType: 'srflx' },
    ])).toBe(false)
    expect(selectedPairUsesTailscale([])).toBe(false)
  })
})
