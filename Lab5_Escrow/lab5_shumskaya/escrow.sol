// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    address payable public immutable buyer;
    address payable public immutable seller;
    address public immutable arbiter;

    uint256 public amount;
    bool public isFundsReleased;

    modifier onlyBuyer() {
        require(msg.sender == buyer, "Access denied: only buyer");
        _;
    }

    modifier onlySeller() {
        require(msg.sender == seller, "Access denied: only seller");
        _;
    }

    modifier onlyArbiter() {
        require(msg.sender == arbiter, "Access denied: only arbiter");
        _;
    }

    modifier onlyBuyerOrArbiter() {
        require(
            msg.sender == buyer || msg.sender == arbiter,
            "Access denied: only buyer or arbiter"
        );
        _;
    }

    modifier onlySellerOrArbiter() {
        require(
            msg.sender == seller || msg.sender == arbiter,
            "Access denied: only seller or arbiter"
        );
        _;
    }

    modifier onlyParticipant() {
        require(
            msg.sender == buyer || msg.sender == seller || msg.sender == arbiter,
            "Access denied: not a participant"
        );
        _;
    }

    modifier fundsNotReleased() {
        require(!isFundsReleased, "Funds have already been released");
        _;
    }

    event FundsDeposited(address indexed buyer, uint256 amount);
    event FundsReleasedToSeller(address indexed seller, uint256 amount, address triggeredBy);
    event FundsRefundedToBuyer(address indexed buyer, uint256 amount, address triggeredBy);

    constructor(address payable _seller, address _arbiter) payable {
        require(_seller != address(0), "Seller is zero address");
        require(_arbiter != address(0), "Arbiter is zero address");
        require(msg.value > 0, "Deposit must be greater than 0");
        require(msg.sender != _seller, "Seller cannot be buyer");
        require(msg.sender != _arbiter, "Arbiter cannot be buyer");
        require(_seller != _arbiter, "Arbiter cannot be seller");

        buyer = payable(msg.sender);
        seller = _seller;
        arbiter = _arbiter;
        amount = msg.value;
        isFundsReleased = false;

        emit FundsDeposited(buyer, msg.value);
    }

    function releaseFunds() external onlyBuyerOrArbiter fundsNotReleased {
        require(amount > 0, "No funds to release");

        isFundsReleased = true;
        uint256 payout = amount;
        amount = 0;

        (bool success, ) = seller.call{value: payout}("");
        require(success, "Transfer to seller failed");

        emit FundsReleasedToSeller(seller, payout, msg.sender);
    }

    function refundBuyer() external onlySellerOrArbiter fundsNotReleased {
        require(amount > 0, "No funds to refund");

        isFundsReleased = true;
        uint256 payout = amount;
        amount = 0;

        (bool success, ) = buyer.call{value: payout}("");
        require(success, "Refund to buyer failed");

        emit FundsRefundedToBuyer(buyer, payout, msg.sender);
    }

    function getBalance() external view onlyParticipant returns (uint256) {
        return address(this).balance;
    }

    function getDealStatus() external view onlyParticipant returns (bool) {
        return isFundsReleased;
    }

    receive() external payable {
        revert("Direct payments not allowed");
    }
}
