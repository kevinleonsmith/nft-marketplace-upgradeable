"use client";

import { useState } from "react";
import {
  useWriteContract,
  useWaitForTransactionReceipt,
  useConnection,
  useReadContract,
} from "wagmi";
import { parseEther, formatEther } from "viem";
import { CONTRACT_ADDRESSES, isDeployed } from "@/lib/contracts";
import { Field } from "@/components/Field";
import { TxButton } from "@/components/TxButton";
import MarketplaceAbi from "@/abis/NFTMarketplace.json";

type Tab = "list" | "buy" | "offer" | "accept";

export default function MarketplacePage() {
  const [tab, setTab] = useState<Tab>("list");
  const { address } = useConnection();

  // Shared fields
  const [nftContract, setNftContract] = useState("");
  const [tokenId, setTokenId] = useState("");
  const [price, setPrice] = useState("");
  const [buyer, setBuyer] = useState("");
  const [duration, setDuration] = useState("86400");

  const mktAddr = CONTRACT_ADDRESSES.marketplace;
  const { writeContract, data: hash, isPending, error, reset } = useWriteContract();
  const { isLoading: isConfirming, isSuccess } = useWaitForTransactionReceipt({ hash });

  // Read listing for the entered token
  const { data: listing } = useReadContract({
    address: mktAddr,
    abi: MarketplaceAbi,
    functionName: "listings",
    args: nftContract && tokenId
      ? [nftContract as `0x${string}`, BigInt(tokenId || "0")]
      : undefined,
    query: { enabled: Boolean(nftContract && tokenId) },
  });

  const [lSeller, lPrice] = (listing as [`0x${string}`, bigint]) ?? ["", 0n];

  function handleList() {
    writeContract({
      address: mktAddr,
      abi: MarketplaceAbi,
      functionName: "listItem",
      args: [nftContract as `0x${string}`, BigInt(tokenId), parseEther(price || "0")],
    });
  }

  function handleCancel() {
    writeContract({
      address: mktAddr,
      abi: MarketplaceAbi,
      functionName: "cancelListing",
      args: [nftContract as `0x${string}`, BigInt(tokenId)],
    });
  }

  function handleBuy() {
    writeContract({
      address: mktAddr,
      abi: MarketplaceAbi,
      functionName: "buyItem",
      args: [nftContract as `0x${string}`, BigInt(tokenId)],
      value: lPrice || parseEther(price || "0"),
    });
  }

  function handleOffer() {
    writeContract({
      address: mktAddr,
      abi: MarketplaceAbi,
      functionName: "makeOffer",
      args: [nftContract as `0x${string}`, BigInt(tokenId), BigInt(duration)],
      value: parseEther(price || "0"),
    });
  }

  function handleCancelOffer() {
    writeContract({
      address: mktAddr,
      abi: MarketplaceAbi,
      functionName: "cancelOffer",
      args: [nftContract as `0x${string}`, BigInt(tokenId)],
    });
  }

  function handleAccept() {
    writeContract({
      address: mktAddr,
      abi: MarketplaceAbi,
      functionName: "acceptOffer",
      args: [nftContract as `0x${string}`, BigInt(tokenId), buyer as `0x${string}`],
    });
  }

  const tabs: { id: Tab; label: string }[] = [
    { id: "list", label: "List / Cancel" },
    { id: "buy", label: "Buy" },
    { id: "offer", label: "Make Offer" },
    { id: "accept", label: "Accept Offer" },
  ];

  return (
    <div className="space-y-6 max-w-lg">
      <h1 className="text-xl font-bold">Marketplace</h1>

      {!isDeployed(mktAddr) && (
        <p className="text-sm text-yellow-400">Marketplace address not set in .env.local</p>
      )}

      <div className="flex gap-2 flex-wrap">
        {tabs.map((t) => (
          <button
            key={t.id}
            onClick={() => { setTab(t.id); reset(); }}
            className={`rounded-md px-3 py-1.5 text-sm font-medium transition-colors
              ${tab === t.id ? "bg-blue-600 text-white" : "bg-gray-800 text-gray-400 hover:text-white"}`}
          >
            {t.label}
          </button>
        ))}
      </div>

      <div className="space-y-4">
        <Field label="NFT Contract" value={nftContract} onChange={setNftContract} placeholder="0x…" />
        <Field label="Token ID" value={tokenId} onChange={setTokenId} type="number" />

        {lSeller && lSeller !== "0x0000000000000000000000000000000000000000" && (
          <div className="rounded-md bg-gray-800 px-3 py-2 text-sm">
            Listed by <span className="font-mono">{lSeller.slice(0, 8)}…</span> at{" "}
            <strong>{formatEther(lPrice)} ETH</strong>
          </div>
        )}

        {tab === "list" && (
          <>
            <Field label="Price (ETH)" value={price} onChange={setPrice} type="number" placeholder="0.1" />
            <div className="flex gap-2">
              <TxButton onClick={handleList} disabled={isPending || isConfirming || !price || !tokenId} hash={hash} label="List Item" />
              <TxButton onClick={handleCancel} disabled={isPending || isConfirming || !tokenId} hash={hash} label="Cancel Listing" className="bg-red-700 hover:bg-red-600" />
            </div>
          </>
        )}

        {tab === "buy" && (
          <TxButton onClick={handleBuy} disabled={isPending || isConfirming || !tokenId} hash={hash} label={lPrice ? `Buy for ${formatEther(lPrice)} ETH` : "Buy"} />
        )}

        {tab === "offer" && (
          <>
            <Field label="Offer Amount (ETH)" value={price} onChange={setPrice} type="number" placeholder="0.05" />
            <Field label="Duration (seconds)" value={duration} onChange={setDuration} type="number" />
            <div className="flex gap-2">
              <TxButton onClick={handleOffer} disabled={isPending || isConfirming || !price || !tokenId} hash={hash} label="Make Offer" />
              <TxButton onClick={handleCancelOffer} disabled={isPending || isConfirming || !tokenId} hash={hash} label="Cancel Offer" className="bg-red-700 hover:bg-red-600" />
            </div>
          </>
        )}

        {tab === "accept" && (
          <>
            <Field label="Buyer Address" value={buyer} onChange={setBuyer} placeholder="0x…" />
            <TxButton onClick={handleAccept} disabled={isPending || isConfirming || !buyer || !tokenId} hash={hash} label="Accept Offer" />
          </>
        )}
      </div>

      {isSuccess && <p className="text-sm text-green-400">✓ Success — tx: {hash?.slice(0, 10)}…</p>}
      {error && <p className="text-sm text-red-400 break-all">{error.message}</p>}
    </div>
  );
}
