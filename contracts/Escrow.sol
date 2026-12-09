// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
contract Escrow {
    enum State { Locked, Released, Refunded } 
    address public immutable buyer;     
    address public immutable seller;    
    address public immutable arbiter;
    uint256 public immutable deposited; 
    State   public state;

    event Deposited(address indexed buyer, uint256 amount);
    event Released(address indexed by, address indexed to, uint256 amount); 
    event Refunded(address indexed by, address indexed to, uint256 amount);

    constructor(address _seller, address _arbiter) payable { 

        require(msg.value > 0, "Escrow: deposit required"); 

        require(_seller != address(0), "Escrow: zero address"); 
        require(_arbiter != address(0), "Escrow: zero address"); 

        require(msg.sender != _seller, "Escrow: parties must differ"); 
        require(msg.sender != _arbiter, "Escrow: parties must differ"); 

        require(_seller != _arbiter, "Escrow: parties must differ");

        buyer     = msg.sender; 
        seller    = _seller; 
        arbiter   = _arbiter;
        deposited = msg.value; 
        state     = State.Locked;

        emit Deposited(msg.sender, msg.value);
    }

    function releaseToSeller() external { 
        require( 
            msg.sender == buyer || msg.sender == seller || msg.sender == arbiter, 
            "Escrow: caller is not a party"
        );

        require(
            msg.sender == buyer || msg.sender == arbiter, 
            "Escrow: only buyer or arbiter"
        );

        require(state == State.Locked, "Escrow: already settled");

        uint256 amount = address(this).balance;  
        state = State.Released;
        emit Released(msg.sender, seller, amount);

        (bool ok, ) = payable(seller).call{value: amount}("");
        require(ok, "Escrow: transfer failed");
    }

    function refundToBuyer() external { 
        require(
            msg.sender == buyer || msg.sender == seller || msg.sender == arbiter, 
            "Escrow: caller is not a party"
        );

        require(
            msg.sender == seller || msg.sender == arbiter, 
            "Escrow: only seller or arbiter"
        );

        require(state == State.Locked, "Escrow: already settled");

        uint256 amount = address(this).balance;
        state = State.Refunded;
        emit Refunded(msg.sender, buyer, amount);

        (bool ok, ) = payable(buyer).call{value: amount}("");
        require(ok, "Escrow: transfer failed");
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }

    function isSettled() external view returns (bool) { 
        return state != State.Locked;
    }
}