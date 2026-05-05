// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

/**
 * @title EMAOracle
 * @notice Exponentially-weighted moving average price. Cheaper than TWAP
 *         (one slot per market) but more sensitive to recent moves —
 *         appropriate for funding-rate inputs where TWAP would lag.
 *
 *         Update rule: ema_new = ema_prev * exp(-dt/τ) + price * (1 - exp(-dt/τ))
 *         where τ is the time constant in seconds. We approximate exp(-x)
 *         via 1 - x + x²/2 (good to 1e-3 for x ≤ 0.5), then clamp.
 */
contract EMAOracle {
    error NotUpdater();

    struct State {
        uint128 ema;       // current EMA value, in price scale
        uint64 timestamp;  // last update
        uint64 timeConstant; // τ in seconds
    }

    address public immutable updater;
    mapping(bytes32 => State) public state;

    constructor(address updater_) {
        updater = updater_;
    }

    function configure(bytes32 market, uint64 timeConstant) external {
        require(msg.sender == updater, "EMA: not updater");
        state[market].timeConstant = timeConstant;
    }

    function update(bytes32 market, uint256 price) external {
        if (msg.sender != updater) revert NotUpdater();
        State storage s = state[market];
        uint64 nowTs = uint64(block.timestamp);

        if (s.timestamp == 0 || s.timeConstant == 0) {
            s.ema = uint128(price);
            s.timestamp = nowTs;
            return;
        }
        uint256 dt = nowTs - s.timestamp;
        uint256 tau = s.timeConstant;
        // alpha (1e18 fp) = 1 - exp(-dt/tau). Approx: dt/tau - (dt/tau)²/2 clamped to [0, 1e18].
        uint256 x = (dt * 1e18) / tau;
        if (x > 1e18) x = 1e18;
        uint256 alpha = x - (x * x) / 2e18;
        if (alpha > 1e18) alpha = 1e18;

        uint256 oneMinus = 1e18 - alpha;
        s.ema = uint128((uint256(s.ema) * oneMinus + price * alpha) / 1e18);
        s.timestamp = nowTs;
    }

    function read(bytes32 market) external view returns (uint256) {
        return uint256(state[market].ema);
    }
}
