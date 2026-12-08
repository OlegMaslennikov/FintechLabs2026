// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    address payable public buyer;
    address payable public seller;
    address public guarantor;
    bool public isFinished;

    constructor(address payable _seller, address _guarantor) payable {
        require(msg.value > 0, "Need to send ETH to start the deal");
        require(_seller != address(0) && _guarantor != address(0), "Invalid address");
        buyer = payable(msg.sender);
        seller = _seller;
        guarantor = _guarantor;
    }

    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }

    function releaseToSeller() public {
        require(
            msg.sender == buyer || msg.sender == guarantor,
            "Only buyer or guarantor can release funds"
        );
        require(!isFinished, "Funds have already been transferred");
        isFinished = true;
        (bool ok, ) = seller.call{value: address(this).balance}("");
        require(ok, "Transfer to seller failed");
    }

    function refundToBuyer() public {
        require(
            msg.sender == seller || msg.sender == guarantor,
            "Only seller or guarantor can refund funds"
        );
        require(!isFinished, "Funds have already been transferred");
        isFinished = true;
        (bool ok, ) = buyer.call{value: address(this).balance}("");
        require(ok, "Refund to buyer failed");
    }
}