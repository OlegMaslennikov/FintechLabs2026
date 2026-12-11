// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    enum State {
        Locked,
        Completed,
        Refunded
    }

    address public immutable buyer;
    address public immutable seller;
    address public immutable arbiter;
    State public state;

    event Deposited(address indexed buyer, uint256 amount);
    event ReleasedToSeller(address indexed caller, address indexed seller, uint256 amount);
    event RefundedToBuyer(address indexed caller, address indexed buyer, uint256 amount);

    error InvalidAddress();
    error ZeroDeposit();
    error UnauthorizedCaller();
    error DealAlreadySettled();
    error TransferFailed();


    constructor(address _seller, address _arbiter) payable {
        if (msg.sender == address(0) || _seller == address(0) || _arbiter == address(0)) {
            revert InvalidAddress();
        }
        if (_seller == msg.sender || _arbiter == msg.sender || _seller == _arbiter) {
            revert InvalidAddress();
        }
        if (msg.value == 0) {
            revert ZeroDeposit();
        }

        buyer = msg.sender;
        seller = _seller;
        arbiter = _arbiter;
        state = State.Locked;

        emit Deposited(buyer, msg.value);
    }

    modifier onlyParticipants() {
        if (msg.sender != buyer && msg.sender != seller && msg.sender != arbiter) {
            revert UnauthorizedCaller();
        }
        _;
    }

    modifier onlyWhenLocked() {
        if (state != State.Locked) {
            revert DealAlreadySettled();
        }
        _;
    }

    function releaseToSeller() external onlyParticipants onlyWhenLocked {
        if (msg.sender != buyer && msg.sender != arbiter) {
            revert UnauthorizedCaller();
        }

        uint256 amount = address(this).balance;
        state = State.Completed;

        emit ReleasedToSeller(msg.sender, seller, amount);

        (bool success, ) = payable(seller).call{value: amount}("");
        if (!success) {
            revert TransferFailed();
        }
    }

    function refundToBuyer() external onlyParticipants onlyWhenLocked {
        if (msg.sender != seller && msg.sender != arbiter) {
            revert UnauthorizedCaller();
        }

        uint256 amount = address(this).balance;
        state = State.Refunded;

        emit RefundedToBuyer(msg.sender, buyer, amount);

        (bool success, ) = payable(buyer).call{value: amount}("");
        if (!success) {
            revert TransferFailed();
        }
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}