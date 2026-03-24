"use client";

import { useConnect, useConnection, useDisconnect } from "wagmi";
import { useEffect, useState } from "react";

export function WalletBar() {
  const { address, isConnected, chain } = useConnection();
  const { connect, connectors } = useConnect();
  const { disconnect } = useDisconnect();
  const [mounted, setMounted] = useState(false);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/exhaustive-deps
    setMounted(true);
  }, []);

  if (!mounted) {
    return (
      <div className="h-9 w-32 rounded-md bg-gray-800 animate-pulse" />
    );
  }

  if (isConnected && address) {
    return (
      <div className="flex items-center gap-3">
        <span className="text-sm text-gray-400">
          {chain?.name ?? "Unknown"} ·{" "}
          <span className="font-mono">
            {address.slice(0, 6)}…{address.slice(-4)}
          </span>
        </span>
        <button
          onClick={() => disconnect()}
          className="rounded-md bg-red-600 px-3 py-1 text-sm font-medium text-white hover:bg-red-500"
        >
          Disconnect
        </button>
      </div>
    );
  }

  return (
    <div className="flex gap-2">
      {connectors.map((c) => (
        <button
          key={c.uid}
          onClick={() => connect({ connector: c })}
          className="rounded-md bg-blue-600 px-3 py-1 text-sm font-medium text-white hover:bg-blue-500"
        >
          {c.name}
        </button>
      ))}
    </div>
  );
}
