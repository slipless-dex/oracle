// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

interface IAggregatorV3 {
    function decimals() external view returns (uint8);
    function latestRoundData() external view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);
}

/**
 * @title ChainlinkAdapter
 * @notice Maps a Slipless `marketId` to a Chainlink feed. Returns a price
 *         normalised to a configured `priceScale` so engine math doesn't
 *         have to know about per-feed decimals.
 *
 *         Stale-price protection is a hard requirement: feeds with no
 *         update in `staleAfter` seconds revert.
 */
contract ChainlinkAdapter {
    error FeedNotConfigured();
    error StalePrice();
    error NegativePrice();

    struct FeedConfig {
        IAggregatorV3 feed;
        uint8 feedDecimals;
        uint8 priceDecimals;
        uint32 staleAfter;
    }

    mapping(bytes32 => FeedConfig) public feeds;
    address public immutable owner;

    event FeedSet(bytes32 indexed marketId, address feed);

    constructor(address owner_) {
        owner = owner_;
    }

    function setFeed(bytes32 marketId, IAggregatorV3 feed, uint8 priceDecimals, uint32 staleAfter) external {
        require(msg.sender == owner, "Adapter: not owner");
        feeds[marketId] = FeedConfig({
            feed: feed,
            feedDecimals: feed.decimals(),
            priceDecimals: priceDecimals,
            staleAfter: staleAfter
        });
        emit FeedSet(marketId, address(feed));
    }

    function read(bytes32 marketId) external view returns (uint256) {
        FeedConfig memory c = feeds[marketId];
        if (address(c.feed) == address(0)) revert FeedNotConfigured();
        (, int256 answer,, uint256 updatedAt,) = c.feed.latestRoundData();
        if (answer <= 0) revert NegativePrice();
        if (block.timestamp - updatedAt > c.staleAfter) revert StalePrice();

        if (c.feedDecimals == c.priceDecimals) return uint256(answer);
        if (c.feedDecimals > c.priceDecimals) {
            return uint256(answer) / 10 ** (c.feedDecimals - c.priceDecimals);
        }
        return uint256(answer) * 10 ** (c.priceDecimals - c.feedDecimals);
    }
}
