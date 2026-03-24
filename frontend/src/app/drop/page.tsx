"use client";

import { useState } from "react";
import { useWriteContract, useWaitForTransactionReceipt } from "wagmi";
import { CONTRACT_ADDRESSES, isDeployed } from "@/lib/contracts";
import { Field } from "@/components/Field";
import { TxButton } from "@/components/TxButton";
import CreatorDropAbi from "@/abis/CreatorDropNFT.json";

export default function DropPage() {
  const [to, setTo] = useState("");
  const [uri, setUri] = useState("");
  const [nonce, setNonce] = useState("");
  const [sig, setSig] = useState("");

  const dropAddr = CONTRACT_ADDRESSES.creatorDrop;
  const { writeContract, data: hash, isPending, error } = useWriteContract();
  const { isLoading: isConfirming, isSuccess } = useWaitForTransactionReceipt({ hash });

  function mint() {
    writeContract({
      address: dropAddr,
      abi: CreatorDropAbi,
      functionName: "mintWithSignature",
      args: [to as `0x${string}`, uri, BigInt(nonce), sig as `0x${string}`],
    });
  }

  const ready = to && uri && nonce && sig && isDeployed(dropAddr);

  return (
    <div className="space-y-6 max-w-lg">
      <div>
        <h1 className="text-xl font-bold">Creator Drop</h1>
        <p className="text-sm text-gray-400 mt-1">
          Mint a token using a voucher signed off-chain by the creator.
          The signer must have the <code className="font-mono">SIGNER_ROLE</code> on the contract.
        </p>
      </div>

      {!isDeployed(dropAddr) && (
        <p className="text-sm text-yellow-400">CreatorDrop address not set in .env.local</p>
      )}

      <div className="space-y-4">
        <Field label="Recipient" value={to} onChange={setTo} placeholder="0x…" />
        <Field label="Token URI" value={uri} onChange={setUri} placeholder="ipfs://…" />
        <Field label="Nonce" value={nonce} onChange={setNonce} type="number" placeholder="0" />
        <label className="flex flex-col gap-1">
          <span className="text-xs font-medium text-gray-400 uppercase tracking-wide">Signature</span>
          <textarea
            value={sig}
            onChange={(e) => setSig(e.target.value)}
            placeholder="0x… (65-byte EIP-712 sig from the creator)"
            rows={3}
            className="rounded-md border border-gray-700 bg-gray-900 px-3 py-2 text-sm
              text-gray-100 placeholder-gray-600 focus:border-blue-500 focus:outline-none resize-none font-mono"
          />
        </label>
      </div>

      <TxButton
        onClick={mint}
        disabled={!ready || isPending || isConfirming}
        hash={hash}
        label="Mint with Signature"
      />

      {isSuccess && <p className="text-sm text-green-400">✓ Minted — tx: {hash?.slice(0, 10)}…</p>}
      {error && <p className="text-sm text-red-400 break-all">{error.message}</p>}

      <div className="rounded-md border border-gray-800 bg-gray-900 p-4 text-sm space-y-1">
        <p className="font-medium text-gray-300">Generating a voucher (off-chain)</p>
        <p className="text-gray-500">Run against a local Anvil node:</p>
        <pre className="text-xs text-gray-400 overflow-auto whitespace-pre-wrap">
{`cast call <dropAddr> "MINT_VOUCHER_TYPEHASH()(bytes32)"
# Then sign the EIP-712 struct with the signer's key using cast wallet sign.`}
        </pre>
      </div>
    </div>
  );
}
