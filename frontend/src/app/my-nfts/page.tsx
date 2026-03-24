"use client";

import { useState } from "react";
import { useReadContract, useWriteContract, useWaitForTransactionReceipt, useConnection } from "wagmi";
import { parseEther } from "viem";
import { CONTRACT_ADDRESSES, isDeployed } from "@/lib/contracts";
import { Field } from "@/components/Field";
import { TxButton } from "@/components/TxButton";
import EnumerableAbi from "@/abis/EnumerableNFTUpgradeable.json";
import MarketplaceAbi from "@/abis/NFTMarketplace.json";

function TokenRow({ tokenId, owner }: { tokenId: bigint; owner: string }) {
  const [price, setPrice] = useState("");
  const mktAddr = CONTRACT_ADDRESSES.marketplace;
  const nftAddr = CONTRACT_ADDRESSES.enumerableNft;

  const { writeContract, data: hash, isPending } = useWriteContract();
  const { isLoading } = useWaitForTransactionReceipt({ hash });

  const { data: uri } = useReadContract({
    address: nftAddr,
    abi: EnumerableAbi,
    functionName: "tokenURI",
    args: [tokenId],
  });

  function approve() {
    writeContract({ address: nftAddr, abi: EnumerableAbi, functionName: "approve", args: [mktAddr, tokenId] });
  }

  function list() {
    writeContract({
      address: mktAddr,
      abi: MarketplaceAbi,
      functionName: "listItem",
      args: [nftAddr, tokenId, parseEther(price || "0")],
    });
  }

  return (
    <div className="rounded-md border border-gray-800 bg-gray-900 p-4 space-y-3">
      <div className="flex items-center justify-between">
        <span className="font-mono text-sm text-gray-300">#{tokenId.toString()}</span>
        <span className="text-xs text-gray-500 truncate max-w-[60%]">{uri as string ?? "…"}</span>
      </div>
      <div className="flex gap-2 items-end">
        <div className="flex-1">
          <Field label="List price (ETH)" value={price} onChange={setPrice} type="number" placeholder="0.1" />
        </div>
        <TxButton onClick={approve} disabled={isPending || isLoading} hash={hash} label="Approve" className="mb-0" />
        <TxButton onClick={list} disabled={isPending || isLoading || !price} hash={hash} label="List" className="mb-0" />
      </div>
    </div>
  );
}

export default function MyNFTsPage() {
  const { address } = useConnection();
  const nftAddr = CONTRACT_ADDRESSES.enumerableNft;

  const { data: balance } = useReadContract({
    address: nftAddr,
    abi: EnumerableAbi,
    functionName: "balanceOf",
    args: address ? [address] : undefined,
    query: { enabled: Boolean(address) },
  });

  const tokenCount = Number(balance ?? 0n);
  const tokenIds = Array.from({ length: tokenCount }, (_, i) => BigInt(i));

  // Resolve actual token IDs by index
  const tokenIdQueries = tokenIds.map((i) =>
    useReadContract({
      address: nftAddr,
      abi: EnumerableAbi,
      functionName: "tokenOfOwnerByIndex",
      args: address ? [address, i] : undefined,
      query: { enabled: Boolean(address) },
    })
  );

  const resolvedIds = tokenIdQueries
    .map((q) => q.data as bigint | undefined)
    .filter((id): id is bigint => id !== undefined);

  if (!isDeployed(nftAddr)) {
    return <p className="text-yellow-400 text-sm">EnumerableNFT address not set in .env.local</p>;
  }

  if (!address) {
    return <p className="text-gray-400 text-sm">Connect your wallet to view your NFTs.</p>;
  }

  return (
    <div className="space-y-6">
      <h1 className="text-xl font-bold">My NFTs <span className="text-gray-500 text-base font-normal">({tokenCount})</span></h1>

      {tokenCount === 0 && <p className="text-gray-400 text-sm">No EnumerableNFTs found for this address.</p>}

      <div className="space-y-3">
        {resolvedIds.map((id) => (
          <TokenRow key={id.toString()} tokenId={id} owner={address} />
        ))}
      </div>
    </div>
  );
}
