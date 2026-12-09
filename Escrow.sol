// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    address public buyer;
    address public seller;
    address public arbiter; // Гарант

    bool public isCompleted;

    event Deposited(address indexed buyer, uint256 amount);
    event ReleasedToSeller(address indexed seller, uint256 amount, address triggeredBy);
    event RefundedToBuyer(address indexed buyer, uint256 amount, address triggeredBy);

    modifier onlyBuyerOrArbiter() {
        require(
            msg.sender == buyer || msg.sender == arbiter,
            "Access denied: only buyer or arbiter can call this"
        );
        _;
    }

    modifier onlySellerOrArbiter() {
        require(
            msg.sender == seller || msg.sender == arbiter,
            "Access denied: only seller or arbiter can call this"
        );
        _;
    }

    modifier notCompleted() {
        require(!isCompleted, "Escrow is already completed");
        _;
    }

    constructor(address _seller, address _arbiter) payable {
        require(_seller != address(0), "Invalid seller address");
        require(_arbiter != address(0), "Invalid arbiter address");
        require(msg.value > 0, "Deposit amount must be greater than 0");
        require(
            msg.sender != _seller && msg.sender != _arbiter && _seller != _arbiter,
            "Roles must be assigned to different addresses"
        );

        buyer = msg.sender;
        seller = _seller;
        arbiter = _arbiter;
        isCompleted = false;

        emit Deposited(buyer, msg.value);
    }

    function releaseToSeller() external onlyBuyerOrArbiter notCompleted {
        uint256 balance = address(this).balance;
        require(balance > 0, "Contract balance is empty");

        isCompleted = true;

        (bool success, ) = payable(seller).call{value: balance}("");
        require(success, "Transfer to seller failed");

        emit ReleasedToSeller(seller, balance, msg.sender);
    }

    function refundToBuyer() external onlySellerOrArbiter notCompleted {
        uint256 balance = address(this).balance;
        require(balance > 0, "Contract balance is empty");

        isCompleted = true;

        (bool success, ) = payable(buyer).call{value: balance}("");
        require(success, "Refund to buyer failed");

        emit RefundedToBuyer(buyer, balance, msg.sender);
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
