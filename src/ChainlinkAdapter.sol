// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

interface IAggregatorV3 {
    function decimals() external view returns (uint8);
    function latestRoundData() external view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);
}

contract ChainlinkAdapter {
    error FeedNotConfigured();
    error StalePrice();
    error NegativePrice();
    error NotOwner();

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
        if (msg.sender != owner) revert NotOwner();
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
