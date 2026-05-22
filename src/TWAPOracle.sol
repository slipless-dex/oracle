// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

contract TWAPOracle {
    error WindowTooLong();
    error NoDataInWindow();
    error NotUpdater();

    struct Observation {
        uint64 timestamp;
        uint192 cumulativePrice;
    }

    // 1 hour at 1 obs / 4s
    uint256 internal constant CARDINALITY = 900;

    address public immutable updater;

    mapping(bytes32 => Observation[CARDINALITY]) internal observations;
    mapping(bytes32 => uint256) public head;

    constructor(address updater_) {
        updater = updater_;
    }

    function update(bytes32 market, uint256 price) external {
        if (msg.sender != updater) revert NotUpdater();
        Observation[CARDINALITY] storage buf = observations[market];
        uint256 h = head[market];
        Observation storage prev = buf[h];

        uint64 nowTs = uint64(block.timestamp);
        uint192 dCum;
        if (prev.timestamp == 0) {
            dCum = uint192(price);
        } else {
            unchecked { dCum = uint192(price * (nowTs - prev.timestamp)); }
        }

        uint256 next;
        unchecked { next = (h + 1) % CARDINALITY; }
        buf[next] = Observation({
            timestamp: nowTs,
            cumulativePrice: prev.cumulativePrice + dCum
        });
        head[market] = next;
    }

    function consult(bytes32 market, uint256 window) external view returns (uint256) {
        if (window == 0 || window > CARDINALITY * 4) revert WindowTooLong();
        Observation[CARDINALITY] storage buf = observations[market];
        uint256 h = head[market];
        Observation storage now_ = buf[h];

        uint64 target = uint64(block.timestamp - window);
        for (uint256 i = 1; i < CARDINALITY;) {
            uint256 idx = (h + CARDINALITY - i) % CARDINALITY;
            Observation storage o = buf[idx];
            if (o.timestamp != 0 && o.timestamp <= target) {
                uint256 dt = now_.timestamp - o.timestamp;
                if (dt == 0) revert NoDataInWindow();
                return (now_.cumulativePrice - o.cumulativePrice) / dt;
            }
            unchecked { ++i; }
        }
        revert NoDataInWindow();
    }
}
