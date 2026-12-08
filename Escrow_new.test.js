/* eslint-disable no-undef */
const { expect } = require("chai");
const { ethers } = require("ethers");

describe("Тестирование контракта Escrow (Гарант сделки)", function () {
    let provider;
    let buyer, seller, arbiter, stranger;
    let EscrowFactory;
    const depositAmount = ethers.utils.parseEther("1.0"); 

    before(async function () {
        // Инициализация провайдера и тестовых аккаунтов в Remix VM (Ethers v5)
        provider = new ethers.providers.Web3Provider(web3Provider);
        buyer = provider.getSigner(0);
        seller = provider.getSigner(1);
        arbiter = provider.getSigner(2);
        stranger = provider.getSigner(3);

        // Загрузка скомпилированного контракта
        const metadata = JSON.parse(await remix.call("fileManager", "getFile", "artifacts/Escrow.json"));
        EscrowFactory = new ethers.ContractFactory(metadata.abi, metadata.data.bytecode.object, buyer);
    });

    it("1. Успешный депозит средств покупателем при создании контракта", async function () {
        const escrow = await EscrowFactory.deploy(
            await seller.getAddress(),
            await arbiter.getAddress(),
            { value: depositAmount }
        );
        await escrow.deployed();

        const contractBalance = await escrow.getBalance();
        expect(contractBalance.toString()).to.equal(depositAmount.toString());
        expect(await escrow.buyer()).to.equal(await buyer.getAddress());
        expect(await escrow.isCompleted()).to.equal(false);
    });

    it("2. Успешный перевод средств продавцу (инициирует покупатель)", async function () {
        const escrow = await EscrowFactory.deploy(
            await seller.getAddress(),
            await arbiter.getAddress(),
            { value: depositAmount }
        );
        await escrow.deployed();

        const sellerBalanceBefore = await provider.getBalance(await seller.getAddress());

        // Покупатель подтверждает получение товара и переводит средства продавцу
        const tx = await escrow.connect(buyer).releaseToSeller();
        await tx.wait();

        const sellerBalanceAfter = await provider.getBalance(await seller.getAddress());
        expect(sellerBalanceAfter.sub(sellerBalanceBefore).toString()).to.equal(depositAmount.toString());
        expect((await escrow.getBalance()).toString()).to.equal("0");
        expect(await escrow.isCompleted()).to.equal(true);
    });

    it("3. Возврат средств покупателю (инициирует продавец)", async function () {
        const escrow = await EscrowFactory.deploy(
            await seller.getAddress(),
            await arbiter.getAddress(),
            { value: depositAmount }
        );
        await escrow.deployed();

        const buyerBalanceBefore = await provider.getBalance(await buyer.getAddress());

        // Продавец отменяет сделку и возвращает деньги покупателю
        const tx = await escrow.connect(seller).refundToBuyer();
        await tx.wait();

        const buyerBalanceAfter = await provider.getBalance(await buyer.getAddress());
        expect(buyerBalanceAfter.sub(buyerBalanceBefore).toString()).to.equal(depositAmount.toString());
        expect((await escrow.getBalance()).toString()).to.equal("0");
        expect(await escrow.isCompleted()).to.equal(true);
    });

    it("4. Решение спора гарантом в пользу продавца и в пользу покупателя", async function () {
        // Сценарий А: Гарант решает спор в пользу продавца
        const escrowA = await EscrowFactory.deploy(
            await seller.getAddress(),
            await arbiter.getAddress(),
            { value: depositAmount }
        );
        await escrowA.deployed();

        await (await escrowA.connect(arbiter).releaseToSeller()).wait();
        expect((await escrowA.getBalance()).toString()).to.equal("0");
        expect(await escrowA.isCompleted()).to.equal(true);

        // Сценарий Б: Гарант решает спор в пользу покупателя
        const escrowB = await EscrowFactory.deploy(
            await seller.getAddress(),
            await arbiter.getAddress(),
            { value: depositAmount }
        );
        await escrowB.deployed();

        await (await escrowB.connect(arbiter).refundToBuyer()).wait();
        expect((await escrowB.getBalance()).toString()).to.equal("0");
        expect(await escrowB.isCompleted()).to.equal(true);
    });

    it("5. Защита от посторонних лиц, неверных ролей и повторного перевода", async function () {
        const escrow = await EscrowFactory.deploy(
            await seller.getAddress(),
            await arbiter.getAddress(),
            { value: depositAmount }
        );
        await escrow.deployed();

        // Посторонний адрес пытается забрать средства
        let failed = false;
        try {
            await escrow.connect(stranger).releaseToSeller();
        } catch (err) {
            failed = true;
        }
        expect(failed).to.equal(true);

        // Покупатель пытается сам себе вернуть деньги без согласия продавца/гаранта
        failed = false;
        try {
            await escrow.connect(buyer).refundToBuyer();
        } catch (err) {
            failed = true;
        }
        expect(failed).to.equal(true);

        // Завершаем сделку корректно
        await (await escrow.connect(buyer).releaseToSeller()).wait();

        // Попытка повторного вызова после закрытия сделки
        failed = false;
        try {
            await escrow.connect(arbiter).releaseToSeller();
        } catch (err) {
            failed = true;
        }
        expect(failed).to.equal(true);
    });
});
