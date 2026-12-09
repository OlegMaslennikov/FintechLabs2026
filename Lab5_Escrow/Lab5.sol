// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    address public immutable buyer;
    address public immutable seller;
    address public immutable guarantor;

    uint256 public immutable amount;
    bool public isCompleted;

    event FundsDeposited(address indexed buyer, uint256 amount);
    event FundsReleasedToSeller(address indexed by, uint256 amount);
    event FundsRefundedToBuyer(address indexed by, uint256 amount);

    error NotAuthorized();
    error AlreadyCompleted();
    error ZeroAmount();
    error TransferFailed();

    modifier onlyParty() {
        if (msg.sender != buyer && msg.sender != seller && msg.sender != guarantor) {
            revert NotAuthorized();
        }
        _;
    }

    modifier notCompleted() {
        if (isCompleted) revert AlreadyCompleted();
        _;
    }

    constructor(address _seller, address _guarantor) payable {
        require(_seller != address(0), "Seller is zero address");
        require(_guarantor != address(0), "Guarantor is zero address");
        require(_guarantor != _seller, "Guarantor == Seller");
        require(_guarantor != msg.sender, "Guarantor == Buyer");
        require(_seller != msg.sender, "Seller == Buyer");
        if (msg.value == 0) revert ZeroAmount();

        buyer = msg.sender;
        seller = _seller;
        guarantor = _guarantor;
        amount = msg.value;

        emit FundsDeposited(msg.sender, msg.value);
    }

    function releaseToSeller() external onlyParty notCompleted {
        if (msg.sender != buyer && msg.sender != guarantor) revert NotAuthorized();
        isCompleted = true;
        _transfer(seller, amount);
        emit FundsReleasedToSeller(msg.sender, amount);
    }

    function refundToBuyer() external onlyParty notCompleted {
        if (msg.sender != seller && msg.sender != guarantor) revert NotAuthorized();
        isCompleted = true;
        _transfer(buyer, amount);
        emit FundsRefundedToBuyer(msg.sender, amount);
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }

    function getStatus() external view returns (bool) {
        return isCompleted;
    }

    function _transfer(address to, uint256 value) private {
        (bool ok, ) = payable(to).call{value: value}("");
        if (!ok) revert TransferFailed();
    }
}