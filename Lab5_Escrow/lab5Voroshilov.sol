pragma solidity ^0.8.24;

contract DealEscrow {
    address payable public immutable buyer;
    address payable public immutable seller;
    address public immutable guarantor;

    bool public completed;

    constructor(address payable _seller, address _guarantor) payable {
        require(msg.value > 0, "Deposit must be positive");
        require(_seller != address(0) && _guarantor != address(0), "Zero address");
        require(msg.sender != _seller && msg.sender != _guarantor && _seller != _guarantor, "Participants must differ");

        buyer = payable(msg.sender);
        seller = _seller;
        guarantor = _guarantor;
    }

    function releaseToSeller() external {
        require(msg.sender == buyer || msg.sender == guarantor, "Not authorized");
        _finish(seller);
    }

    function refundToBuyer() external {
        require(msg.sender == seller || msg.sender == guarantor, "Not authorized");
        _finish(buyer);
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }

    function _finish(address payable recipient) private {
        require(!completed, "Deal already completed");
        completed = true;

        (bool success,) = recipient.call{value: address(this).balance}("");
        require(success, "Transfer failed");
    }
}
