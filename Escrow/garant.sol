// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    enum State {
        Locked,
        Released, 
        Refunded   
    }

    address payable public immutable buyer;
    address payable public immutable seller;
    address public immutable arbiter;
    uint256 public immutable amount;
    State public currentState;

    event Deposited(address indexed buyer, uint256 amount);
    event Released(address indexed seller, uint256 amount, address indexed by);
    event Refunded(address indexed buyer, uint256 amount, address indexed by);

    modifier onlyBuyerOrArbiter() {
        require(
            msg.sender == buyer || msg.sender == arbiter,
            "Only buyer or arbiter can call this"
        );
        _;
    }

    modifier onlySellerOrArbiter() {
        require(
            msg.sender == seller || msg.sender == arbiter,
            "Only seller or arbiter can call this"
        );
        _;
    }

    modifier inState(State expectedState) {
        require(currentState == expectedState, "Invalid contract state");
        _;
    }

    constructor(address payable _seller, address _arbiter) payable {
        require(msg.value > 0, "Deposit must be greater than zero");
        require(_seller != address(0) && _arbiter != address(0), "Invalid address");
        require(msg.sender != _seller && msg.sender != _arbiter && _seller != _arbiter, "Parties must be distinct");

        buyer = payable(msg.sender);
        seller = _seller;
        arbiter = _arbiter;
        amount = msg.value;
        currentState = State.Locked;

        emit Deposited(buyer, amount);
    }

    function releaseFunds() external onlyBuyerOrArbiter inState(State.Locked) {
        currentState = State.Released;

        (bool success, ) = seller.call{value: amount}("");
        require(success, "Transfer to seller failed");

        emit Released(seller, amount, msg.sender);
    }

    function refundBuyer() external onlySellerOrArbiter inState(State.Locked) {
        currentState = State.Refunded;

        (bool success, ) = buyer.call{value: amount}("");
        require(success, "Refund to buyer failed");

        emit Refunded(buyer, amount, msg.sender);
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}