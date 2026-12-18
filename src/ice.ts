// Public STUN servers for discovering the address a desk can be reached on.
// Browsers send a Binding request to every entry at the same time. One URL
// per entry keeps them from being treated as ordered backups of one server.
// A slow or unreachable server does not drop host candidates, or a reflexive
// address another server has already returned. There is no TURN server:
// letters are never relayed.

export const iceServers: RTCIceServer[] = [
  { urls: 'stun:stun.l.google.com:19302' },
  { urls: 'stun:stun.cloudflare.com:3478' },
]

export const iceConfiguration: RTCConfiguration = { iceServers }

const serverReflexiveMark = ' typ srflx'

export function sdpHasServerReflexive(sdp: string): boolean {
  return sdp.includes(serverReflexiveMark)
}

// Manual signaling sends one offer and one answer, so candidates have to be
// in that description. Stop at the first reflexive address. Waiting until
// every server finishes would pause setup for as long as an unreachable
// server takes to time out. timeoutMs is the bound when none of them answer.
export function waitForLocalCandidates(peer: RTCPeerConnection, timeoutMs: number): Promise<void> {
  const sdp = peer.localDescription?.sdp
  if (peer.iceGatheringState === 'complete' || (typeof sdp === 'string' && sdpHasServerReflexive(sdp))) {
    return Promise.resolve()
  }
  return new Promise((resolve) => {
    let timer = 0
    const finish = (): void => {
      window.clearTimeout(timer)
      peer.removeEventListener('icecandidate', onCandidate)
      peer.removeEventListener('icegatheringstatechange', onState)
      resolve()
    }
    const onState = (): void => {
      if (peer.iceGatheringState === 'complete') finish()
    }
    const onCandidate = (event: RTCPeerConnectionIceEvent): void => {
      const candidate = event.candidate
      if (!candidate || candidate.type === 'srflx') finish()
    }
    timer = window.setTimeout(finish, timeoutMs)
    peer.addEventListener('icecandidate', onCandidate)
    peer.addEventListener('icegatheringstatechange', onState)
  })
}
