// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {

    address public buyer;
    address public seller;
    address public arbiter;

    uint256 public amount;
    bool public isClosed;

    event Released(address to, uint256 amount);
    event Refunded(address to, uint256 amount);

    modifier onlyParticipant() {
        require(
            msg.sender == buyer || msg.sender == seller || msg.sender == arbiter,
            "Not a participant"
        );
        _;
    }

    modifier onlyOpen() {
        require(!isClosed, "Deal already closed");
        _;
    }

    constructor(address _seller, address _arbiter) payable {
        require(msg.value > 0, "Need to send ETH");
        buyer = msg.sender;
        seller = _seller;
        arbiter = _arbiter;
        amount = msg.value;
    }

    function releaseToSeller() external onlyParticipant onlyOpen {
        require(msg.sender == buyer || msg.sender == arbiter, "Only buyer or arbiter");

        isClosed = true;   // сначала закрываем сделку
        uint256 value = address(this).balance;
        (bool ok, ) = payable(seller).call{value: value}("");
        require(ok, "Transfer failed");

        emit Released(seller, value);
    }

    function refundToBuyer() external onlyParticipant onlyOpen {
        require(msg.sender == seller || msg.sender == arbiter, "Only seller or arbiter");

        isClosed = true;
        uint256 value = address(this).balance;
        (bool ok, ) = payable(buyer).call{value: value}("");
        require(ok, "Transfer failed");

        emit Refunded(buyer, value);
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}