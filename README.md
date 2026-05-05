<div align="center">
  <a href="https://slipless.xyz">
    <img src=".github/logo.svg" width="140" alt="Slipless" />
  </a>
</div>

<h1 align="center">@slipless/oracle</h1>

<p align="center"><strong>On-chain price oracles — TWAP, EMA, and a Chainlink adapter with staleness checks.</strong></p>

<p align="center">
  <a href="https://github.com/slipless-dex/oracle/actions"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/slipless-dex/oracle/ci.yml?branch=main&style=flat-square&color=5cd8ff&label=ci"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-MIT-ff6bdb?style=flat-square"></a>
  
</p>

<p align="center">
  <a href="https://slipless.xyz">Site</a> &middot;
  <a href="https://app.slipless.xyz">App</a> &middot;
  <a href="https://docs.slipless.xyz">Docs</a> &middot;
  <a href="https://twitter.com/slipless">Twitter</a>
</p>

---

On-chain price oracles for Slipless. Three adapters with different latency/cost trade-offs:

| Contract | Storage | Use case |
| -------- | ------- | -------- |
| `TWAPOracle.sol` | 900-slot ring per market | Mark-price reference for liquidations (lag-tolerant). |
| `EMAOracle.sol` | 1 slot per market | Funding-rate input (sensitive). |
| `ChainlinkAdapter.sol` | 1 slot per feed | Spot index price (Chainlink-trusted). |

Build:

```bash
forge install
forge build
forge test
```

## License

MIT © Slipless Labs
