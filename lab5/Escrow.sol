// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    address payable public buyer;
    address payable public seller;
    address public guarantor;

    bool public completed;

    constructor(address payable _seller, address _guarantor) payable {
        require(msg.value > 0, "deposit required");

        buyer = payable(msg.sender);
        seller = _seller;
        guarantor = _guarantor;
        completed = false;

        require(seller != address(0) && guarantor != address(0), "invalid address");
        require(buyer != seller && buyer != guarantor && seller != guarantor, "different addresses required");
    }

    function paySeller() public {
    require(msg.sender == buyer || msg.sender == guarantor, "access denied");
    require(!completed, "done");

    completed = true;

    (bool success, ) = seller.call{value: address(this).balance}("");
    require(success, "transfer failed");
}
    function refundBuyer() public {
    require(msg.sender == seller || msg.sender == guarantor, "access denied");
    require(!completed, "done");

    completed = true;

    (bool success, ) = buyer.call{value: address(this).balance}("");
    require(success, "refund failed");
}

    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }
}
