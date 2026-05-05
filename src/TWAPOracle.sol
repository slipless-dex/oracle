// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

/**
 * @title TWAPOracle
 * @notice Sliding-window time-weighted average price. Updaters push raw
 *         observations; readers ask for the TWAP over the last `window`
 *         seconds.
 *
 *         Storage layout: a circular buffer of (timestamp, cumulativePrice).
 *         The cumulative is `Σ price_i * dt_i`, so the average over
 *         [a, b] is `(cum_b - cum_a) / (t_b - t_a)`.
 */
contract TWAPOracle {
    error WindowTooLong();
    error NoDataInWindow();

    struct Observation {
        uint64 timestamp;
        uint192 cumulativePrice;
    }

    /// @dev Capacity of the circular buffer per market. 1 hour at 1 obs / 4s.
    uint256 internal constant CARDINALITY = 900;

    address public immutable updater;

    mapping(bytes32 => Observation[CARDINALITY]) internal observations;
    mapping(bytes32 => uint256) public head; // ring index of most recent

    constructor(address updater_) {
        updater = updater_;
    }

    function update(bytes32 market, uint256 price) external {
        require(msg.sender == updater, "TWAP: not updater");
        Observation[CARDINALITY] storage buf = observations[market];
        uint256 h = head[market];
        Observation storage prev = buf[h];

        uint64 nowTs = uint64(block.timestamp);
        uint192 dCum;
        if (prev.timestamp == 0) {
            dCum = uint192(price); // first sample — no dt yet
        } else {
            unchecked { dCum = uint192(price * (nowTs - prev.timestamp)); }
        }

        uint256 next = (h + 1) % CARDINALITY;
        buf[next] = Observation({
            timestamp: nowTs,
            cumulativePrice: prev.cumulativePrice + dCum
        });
        head[market] = next;
    }

    /// @notice TWAP over the last `window` seconds. Reverts on insufficient data.
    function consult(bytes32 market, uint256 window) external view returns (uint256) {
        if (window == 0 || window > CARDINALITY * 4) revert WindowTooLong();
        Observation[CARDINALITY] storage buf = observations[market];
        uint256 h = head[market];
        Observation storage now_ = buf[h];

        uint64 target = uint64(block.timestamp - window);
        // Walk back through the ring until we find an observation older than target.
        for (uint256 i = 1; i < CARDINALITY; i++) {
            uint256 idx = (h + CARDINALITY - i) % CARDINALITY;
            Observation storage o = buf[idx];
            if (o.timestamp == 0) continue;
            if (o.timestamp <= target) {
                uint256 dt = now_.timestamp - o.timestamp;
                if (dt == 0) revert NoDataInWindow();
                return (now_.cumulativePrice - o.cumulativePrice) / dt;
            }
        }
        revert NoDataInWindow();
    }
}
