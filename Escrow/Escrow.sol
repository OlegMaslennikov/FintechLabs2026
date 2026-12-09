// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    address public immutable buyer;
    address public immutable seller;
    address public immutable arbiter;

    uint256 public amount;           
    bool public isCompleted;         

    event FundsDeposited(address indexed buyer, uint256 amount);
    event FundsReleasedToSeller(address indexed seller, uint256 amount);
    event FundsRefundedToBuyer(address indexed buyer, uint256 amount);
    event DisputeResolvedByArbiter(address indexed arbiter, address recipient, uint256 amount);

    modifier onlyBuyer() {
        require(msg.sender == buyer, "Escrow: caller is not buyer");
        _;
    }

    modifier onlySeller() {
        require(msg.sender == seller, "Escrow: caller is not seller");
        _;
    }

    modifier onlyArbiter() {
        require(msg.sender == arbiter, "Escrow: caller is not arbiter");
        _;
    }

    modifier notCompleted() {
        require(!isCompleted, "Escrow: deal already completed");
        _;
    }

    constructor(address _seller, address _arbiter) payable {
        require(_seller != address(0), "Escrow: seller is zero address");
        require(_arbiter != address(0), "Escrow: arbiter is zero address");
        require(_seller != msg.sender, "Escrow: seller == buyer");
        require(_arbiter != msg.sender, "Escrow: arbiter == buyer");
        require(_arbiter != _seller, "Escrow: arbiter == seller");
        require(msg.value > 0, "Escrow: deposit required");

        buyer = msg.sender;
        seller = _seller;
        arbiter = _arbiter;
        amount = msg.value;

        emit FundsDeposited(msg.sender, msg.value);
    }

    function releaseToSeller() external notCompleted {
        require(
            msg.sender == buyer || msg.sender == arbiter,
            "Escrow: only buyer or arbiter can release"
        );

        isCompleted = true;
        uint256 value = amount;
        amount = 0;

        (bool ok, ) = payable(seller).call{value: value}("");
        require(ok, "Escrow: transfer to seller failed");

        if (msg.sender == arbiter) {
            emit DisputeResolvedByArbiter(msg.sender, seller, value);
        }
        emit FundsReleasedToSeller(seller, value);
    }

    function refundToBuyer() external notCompleted {
        require(
            msg.sender == seller || msg.sender == arbiter,
            "Escrow: only seller or arbiter can refund"
        );

        isCompleted = true;
        uint256 value = amount;
        amount = 0;

        (bool ok, ) = payable(buyer).call{value: value}("");
        require(ok, "Escrow: refund to buyer failed");

        if (msg.sender == arbiter) {
            emit DisputeResolvedByArbiter(msg.sender, buyer, value);
        }
        emit FundsRefundedToBuyer(buyer, value);
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
