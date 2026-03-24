// Contract addresses — fill these in after running:
//   forge script script/DeployUpgradeable.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
//
// Then set them in frontend/.env.local:
//   NEXT_PUBLIC_SIMPLE_NFT=0x...
//   NEXT_PUBLIC_ENUMERABLE_NFT=0x...
//   NEXT_PUBLIC_ROYALTY_NFT=0x...
//   NEXT_PUBLIC_MARKETPLACE=0x...
//   NEXT_PUBLIC_MULTI_ARTIST=0x...
//   NEXT_PUBLIC_CREATOR_DROP=0x...

export const CONTRACT_ADDRESSES = {
  simpleNft: (process.env.NEXT_PUBLIC_SIMPLE_NFT ?? "") as `0x${string}`,
  enumerableNft: (process.env.NEXT_PUBLIC_ENUMERABLE_NFT ?? "") as `0x${string}`,
  royaltyNft: (process.env.NEXT_PUBLIC_ROYALTY_NFT ?? "") as `0x${string}`,
  marketplace: (process.env.NEXT_PUBLIC_MARKETPLACE ?? "") as `0x${string}`,
  multiArtist: (process.env.NEXT_PUBLIC_MULTI_ARTIST ?? "") as `0x${string}`,
  creatorDrop: (process.env.NEXT_PUBLIC_CREATOR_DROP ?? "") as `0x${string}`,
} as const;

export function isDeployed(addr: string): addr is `0x${string}` {
  return addr.length > 4 && addr.startsWith("0x");
}
