// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    address public buyer;
    address public seller;
    address public arbiter;

    enum State { AWAITING_DELIVERY, COMPLETE, REFUNDED }
    State public currentState;

    event FundsDeposited(address indexed buyer, uint256 amount);
    event FundsReleased(address indexed seller, uint256 amount);
    event FundsRefunded(address indexed buyer, uint256 amount);

    modifier inState(State expectedState) {
        require(currentState == expectedState, "Deal is already closed");
        _;
    }

    constructor(address _seller, address _arbiter) payable {
        require(_seller != address(0) && _arbiter != address(0), "Invalid addresses");
        require(msg.value > 0, "Deposit must be greater than 0");
        require(msg.sender != _seller && msg.sender != _arbiter, "Buyer cannot be seller or arbiter");

        buyer = msg.sender;
        seller = _seller;
        arbiter = _arbiter;
        currentState = State.AWAITING_DELIVERY;

        emit FundsDeposited(buyer, msg.value);
    }

    function releaseFunds() external inState(State.AWAITING_DELIVERY) {
        require(
            msg.sender == buyer || msg.sender == arbiter,
            "Only buyer or arbiter can release funds"
        );

        currentState = State.COMPLETE;
        uint256 amount = address(this).balance;

        emit FundsReleased(seller, amount);

        (bool success, ) = payable(seller).call{value: amount}("");
        require(success, "Transfer to seller failed");
    }

    function refundBuyer() external inState(State.AWAITING_DELIVERY) {
        require(
            msg.sender == seller || msg.sender == arbiter,
            "Only seller or arbiter can refund buyer"
        );

        currentState = State.REFUNDED;
        uint256 amount = address(this).balance;

        emit FundsRefunded(buyer, amount);

        (bool success, ) = payable(buyer).call{value: amount}("");
        require(success, "Refund to buyer failed");
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
