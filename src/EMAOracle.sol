// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

contract EMAOracle {
    error NotUpdater();

    struct State {
        uint128 ema;
        uint64 timestamp;
        uint64 timeConstant;
    }

    address public immutable updater;
    mapping(bytes32 => State) public state;

    constructor(address updater_) {
        updater = updater_;
    }

    function configure(bytes32 market, uint64 timeConstant) external {
        if (msg.sender != updater) revert NotUpdater();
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
        // alpha = 1 - exp(-dt/tau) ≈ x - x²/2, x = dt/tau, 1e18 fp; clamped to [0, 1e18]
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
