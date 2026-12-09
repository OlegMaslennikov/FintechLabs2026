// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract EscrowGuarantor {
    address payable public immutable buyer;
    address payable public immutable seller;
    address public immutable guarantor;

    uint256 public immutable amount;

    bool public isCompleted;

    event FundsDeposited(address indexed buyer, uint256 amount);
    event FundsReleasedToSeller(address indexed by, uint256 amount);
    event FundsRefundedToBuyer(address indexed by, uint256 amount);

    modifier onlyParties() {
        require(
            msg.sender == buyer || msg.sender == seller || msg.sender == guarantor,
            "Not authorized: caller is not a party to the deal"
        );
        _;
    }

    modifier notCompleted() {
        require(!isCompleted, "Deal already completed");
        _;
    }

    constructor(address payable _seller, address _guarantor) payable {
        require(_seller != address(0), "Seller address is zero");
        require(_guarantor != address(0), "Guarantor address is zero");
        require(_seller != msg.sender, "Seller cannot be buyer");
        require(_guarantor != msg.sender, "Guarantor cannot be buyer");
        require(_guarantor != _seller, "Guarantor cannot be seller");
        require(msg.value > 0, "Deposit must be greater than zero");

        buyer = payable(msg.sender);
        seller = _seller;
        guarantor = _guarantor;
        amount = msg.value;

        emit FundsDeposited(msg.sender, msg.value);
    }

    function releaseToSeller() external onlyParties notCompleted {
        require(
            msg.sender == buyer || msg.sender == guarantor,
            "Only buyer or guarantor can release funds to seller"
        );

        isCompleted = true;
        uint256 balance = address(this).balance;

        (bool success, ) = seller.call{value: balance}("");
        require(success, "Transfer to seller failed");

        emit FundsReleasedToSeller(msg.sender, balance);
    }

    function refundToBuyer() external onlyParties notCompleted {
        require(
            msg.sender == seller || msg.sender == guarantor,
            "Only seller or guarantor can refund funds to buyer"
        );

        isCompleted = true;
        uint256 balance = address(this).balance;

        (bool success, ) = buyer.call{value: balance}("");
        require(success, "Refund to buyer failed");

        emit FundsRefundedToBuyer(msg.sender, balance);
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }

    function getDealStatus() external view returns (
        address _buyer,
        address _seller,
        address _guarantor,
        uint256 _amount,
        uint256 _balance,
        bool _isCompleted
    ) {
        return (buyer, seller, guarantor, amount, address(this).balance, isCompleted);
    }
}
