// Browsers hide a host ICE address behind an mDNS name such as
// "<uuid>.local", on the UDP port the ICE socket is already using.
// Copy each host candidate with a Tailscale IPv4 in place of that name.
// Chrome's default ICE socket is bound to every interface, so a packet
// sent to the Tailscale address on that same port still arrives.
// The original candidates stay, and an empty address leaves the SDP alone.

export const tailscaleAddressKey = 'hedwig-tailscale-address'

export type IceStat = {
  id: string
  type: string
  selectedCandidatePairId?: string
  localCandidateId?: string
  remoteCandidateId?: string
  address?: string
  candidateType?: string
}

export function parseTailscaleIpv4(value: string): string | null {
  const trimmed = value.trim()
  const octets = parseIpv4(trimmed)
  if (!octets) return null
  const [first, second] = octets
  if (first !== 100 || second < 64 || second > 127) return null
  return trimmed
}

export function isTailscaleIpv4(value: string): boolean {
  return parseTailscaleIpv4(value) !== null
}

export function appendTailscaleHostCandidates(sdp: string, address: string): string {
  const ip = parseTailscaleIpv4(address)
  if (!ip || !sdp) return sdp
  const newline = sdp.includes('\r\n') ? '\r\n' : '\n'
  const lines = sdp.split(/\r?\n/)
  const trailingEmpty = lines[lines.length - 1] === ''
  const body = trailingEmpty ? lines.slice(0, -1) : lines.slice()
  const extras: string[] = []
  for (const line of body) {
    const extra = rewrittenHostLine(line, ip)
    if (!extra || body.includes(extra) || extras.includes(extra)) continue
    extras.push(extra)
  }
  if (extras.length === 0) return sdp
  const end = body.findIndex((line) => line.startsWith('a=end-of-candidates'))
  if (end === -1) {
    let last = -1
    body.forEach((line, index) => {
      if (line.startsWith('a=candidate:')) last = index
    })
    body.splice(last + 1, 0, ...extras)
  } else {
    body.splice(end, 0, ...extras)
  }
  return body.join(newline) + (trailingEmpty ? newline : '')
}

function sdpHasUdpHostCandidate(sdp: string): boolean {
  return sdp.split(/\r?\n/).some((line) => isUdpHostLine(line))
}

export function waitForHostCandidate(peer: RTCPeerConnection, timeoutMs: number): Promise<void> {
  if (sdpHasUdpHostCandidate(peer.localDescription?.sdp ?? '')) return Promise.resolve()
  return new Promise((resolve) => {
    let timer = 0
    const finish = (): void => {
      window.clearTimeout(timer)
      peer.removeEventListener('icecandidate', onCandidate)
      peer.removeEventListener('icegatheringstatechange', onState)
      resolve()
    }
    const ready = (): boolean =>
      peer.iceGatheringState === 'complete' || sdpHasUdpHostCandidate(peer.localDescription?.sdp ?? '')
    const onState = (): void => {
      if (ready()) finish()
    }
    const onCandidate = (): void => {
      if (ready()) finish()
    }
    timer = window.setTimeout(finish, timeoutMs)
    peer.addEventListener('icecandidate', onCandidate)
    peer.addEventListener('icegatheringstatechange', onState)
  })
}

export function selectedPairUsesTailscale(reports: Iterable<IceStat>): boolean {
  const byId = new Map<string, IceStat>()
  let selectedId = ''
  for (const report of reports) {
    byId.set(report.id, report)
    if (report.type === 'transport' && report.selectedCandidatePairId) {
      selectedId = report.selectedCandidatePairId
    }
  }
  const pair = byId.get(selectedId)
  if (!pair || pair.type !== 'candidate-pair') return false
  const local = pair.localCandidateId ? byId.get(pair.localCandidateId) : undefined
  const remote = pair.remoteCandidateId ? byId.get(pair.remoteCandidateId) : undefined
  return [local, remote].some((candidate) =>
    candidate?.candidateType === 'host'
    && typeof candidate.address === 'string'
    && isTailscaleIpv4(candidate.address),
  )
}

export function iceStatFromReport(report: RTCStats): IceStat {
  const stat: IceStat = { id: report.id, type: report.type }
  if ('selectedCandidatePairId' in report && typeof report.selectedCandidatePairId === 'string') {
    stat.selectedCandidatePairId = report.selectedCandidatePairId
  }
  if ('localCandidateId' in report && typeof report.localCandidateId === 'string') {
    stat.localCandidateId = report.localCandidateId
  }
  if ('remoteCandidateId' in report && typeof report.remoteCandidateId === 'string') {
    stat.remoteCandidateId = report.remoteCandidateId
  }
  if ('address' in report && typeof report.address === 'string') {
    stat.address = report.address
  }
  if ('candidateType' in report && typeof report.candidateType === 'string') {
    stat.candidateType = report.candidateType
  }
  return stat
}

function isUdpHostLine(line: string): boolean {
  if (!line.startsWith('a=candidate:')) return false
  const tokens = line.slice(2).split(/\s+/)
  return tokens[2]?.toLowerCase() === 'udp' && tokens[7]?.toLowerCase() === 'host'
}

function rewrittenHostLine(line: string, ip: string): string | null {
  if (!isUdpHostLine(line)) return null
  const tokens = line.slice(2).split(/\s+/)
  const current = tokens[4]
  if (!current || current === ip) return null
  if (!current.endsWith('.local') && !isIpAddress(current)) return null
  const foundation = tokens[0]?.slice('candidate:'.length) ?? ''
  if (!foundation) return null
  const copy = tokens.slice()
  copy[0] = `candidate:${foundation}ts`
  copy[4] = ip
  return `a=${copy.join(' ')}`
}

function isIpAddress(value: string): boolean {
  if (value.includes(':')) return /^[0-9a-fA-F:]+$/.test(value)
  return parseIpv4(value) !== null
}

function parseIpv4(value: string): [number, number, number, number] | null {
  const parts = value.split('.')
  if (parts.length !== 4) return null
  const octets: number[] = []
  for (const part of parts) {
    if (!/^\d{1,3}$/.test(part)) return null
    if (part.length > 1 && part.startsWith('0')) return null
    const octet = Number(part)
    if (octet > 255) return null
    octets.push(octet)
  }
  if (octets.length !== 4) return null
  const [first, second, third, fourth] = octets
  if (first === undefined || second === undefined || third === undefined || fourth === undefined) return null
  return [first, second, third, fourth]
}
