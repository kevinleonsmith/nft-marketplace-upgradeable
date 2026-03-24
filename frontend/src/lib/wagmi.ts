import { createConfig, http } from "wagmi";
import { gnosisChiado } from "wagmi/chains";
import { injected } from "wagmi/connectors";

export const config = createConfig({
  chains: [gnosisChiado],
  connectors: [injected()],
  transports: {
    [gnosisChiado.id]: http(),
  },
});
