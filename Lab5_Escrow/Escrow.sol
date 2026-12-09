// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract DealEscrow {
    address payable public buyer;
    address payable public seller;
    address public guarantor;
    bool public completed = false;

    constructor(
        address payable sellerAddress,
        address guarantorAddress
    ) payable {
        require(msg.value > 0, unicode"Необходимо внести депозит");
        require(sellerAddress != address(0), unicode"Укажите ненулевой адрес продавца");
        require(guarantorAddress != address(0), unicode"Укажите ненулевой адрес гаранта");
        require(sellerAddress != msg.sender, unicode"Покупатель и продавец должны иметь разные адреса");
        require(guarantorAddress != msg.sender, unicode"Покупатель и гарант должны иметь разные адреса");
        require(guarantorAddress != sellerAddress, unicode"Продавец и гарант должны иметь разные адреса");

        buyer = payable(msg.sender);
        seller = sellerAddress;
        guarantor = guarantorAddress;
    }

    function releaseToSeller() external {
        require(msg.sender == buyer || msg.sender == guarantor,unicode"Выплату может подтвердить только покупатель или гарант");

        require(!completed, unicode"Сделка уже завершена");
        completed = true;

        (bool success, ) = seller.call{
            value: address(this).balance
        }("");

        require(success, unicode"Не удалось перевести деньги продавцу");
    }

    function refundBuyer() external {
        require(msg.sender == seller || msg.sender == guarantor,unicode"Возврат может подтвердить только продавец или гарант);
        require(!completed, unicode"Сделка уже завершена");
        completed = true;

        (bool success, ) = buyer.call{
            value: address(this).balance
        }("");

        require(success, unicode"Не удалось вернуть деньги покупателю");
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}