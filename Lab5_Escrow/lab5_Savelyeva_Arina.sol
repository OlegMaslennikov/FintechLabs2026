
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Escrow {
    address payable public buyer;
    address payable public seller;
    address public guarantor;

    bool public completed;

    // Создание контракта и внесение средств
    constructor(address payable _seller, address _guarantor) payable {
        require(msg.value > 0, "Deposit required");

        buyer = payable(msg.sender);
        seller = _seller;
        guarantor = _guarantor;

        require(seller != address(0) && guarantor != address(0),
            "Invalid address");
        require(buyer != seller && buyer != guarantor
            && seller != guarantor, "Different addresses required");

        completed = false;
    }

    // Перевод средств продавцу
    function releaseFunds() public {
        require(msg.sender == buyer || msg.sender == guarantor,
            "Access denied");
        require(!completed, "Deal completed");

        completed = true;
        seller.transfer(address(this).balance);
    }

    // Возврат средств покупателю
    function refundBuyer() public {
        require(msg.sender == seller || msg.sender == guarantor,
            "Access denied");
        require(!completed, "Deal completed");

        completed = true;
        buyer.transfer(address(this).balance);
    }

    // Проверка баланса контракта
    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }
}
