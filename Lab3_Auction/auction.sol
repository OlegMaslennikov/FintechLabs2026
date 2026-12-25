// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract SimpleAuction {
    address public owner;
    string public itemName;
    uint256 public highestBid;
    address public highestBidder;
    uint256 public auctionEndTime;
    bool public ended;

    mapping(address => uint256) public bids;

    event NewBid(address indexed bidder, uint256 amount);
    event AuctionFinished(address winner, uint256 amount);
    event Refunded(address indexed bidder, uint256 amount);

    constructor(string memory _itemName, uint256 _durationInDays) {
        owner = msg.sender;
        itemName = _itemName;
        auctionEndTime = block.timestamp + (_durationInDays * 1 minutes); //изменено на минуты а не на дни для теста
    }

    function bid() external payable {
        require(block.timestamp < auctionEndTime, "Auction has already ended");
        require(!ended, "Auction is finished");
        require(msg.value > 0, "Bid must be greater than 0");
        require(msg.value > highestBid, "Bid must be strictly higher than current highest bid");

        if (highestBidder != address(0)) {
            bids[highestBidder] += highestBid;
        }

        highestBidder = msg.sender;
        highestBid = msg.value;

        emit NewBid(msg.sender, msg.value);
    }

    function finishAuction() external {
        require(msg.sender == owner, "Only owner can finish the auction");
        require(block.timestamp >= auctionEndTime, "Auction has not ended yet");
        require(!ended, "Auction already finished");

        ended = true;
        emit AuctionFinished(highestBidder, highestBid);

        if (highestBid > 0) {
            (bool success, ) = owner.call{value: highestBid}("");
            require(success, "Transfer to owner failed");
        }
    }

    function refund() external {
        uint256 refundAmount = bids[msg.sender];
        require(refundAmount > 0, "No funds available for refund");

        bids[msg.sender] = 0;

        (bool success, ) = msg.sender.call{value: refundAmount}("");
        require(success, "Refund transfer failed");

        emit Refunded(msg.sender, refundAmount);
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }

    function isExpired() external view returns (bool) {
        return block.timestamp >= auctionEndTime;
    }
}