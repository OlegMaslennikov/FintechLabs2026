const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("Escrow — Гарант сделки", function () {
  let escrow, buyer, seller, arbiter, stranger;
  let amount;

  beforeEach(async () => {
    [buyer, seller, arbiter, stranger] = await ethers.getSigners();
    amount = ethers.parseEther("1");

    const Escrow = await ethers.getContractFactory("Escrow", buyer);
    escrow = await Escrow.deploy(seller.address, arbiter.address, { value: amount });
    await escrow.waitForDeployment();
  });

  it("1. Покупатель кладёт 1 ETH при создании контракта", async () => {
    expect(await escrow.getBalance()).to.equal(amount);
    expect(await escrow.buyer()).to.equal(buyer.address);
    expect(await escrow.seller()).to.equal(seller.address);
    expect(await escrow.arbiter()).to.equal(arbiter.address);
    expect(await escrow.isClosed()).to.equal(false);
  });

  it("2. Покупатель переводит деньги продавцу", async () => {
    const before = await ethers.provider.getBalance(seller.address);

    await escrow.connect(buyer).releaseToSeller();

    const after = await ethers.provider.getBalance(seller.address);
    expect(after - before).to.equal(amount);
    expect(await escrow.isClosed()).to.equal(true);
  });

  it("3. Продавец возвращает деньги покупателю", async () => {
    const before = await ethers.provider.getBalance(buyer.address);

    await escrow.connect(seller).refundToBuyer();

    const after = await ethers.provider.getBalance(buyer.address);
    expect(after - before).to.equal(amount);
    expect(await escrow.isClosed()).to.equal(true);
  });

  it("4. Гарант решает спор в пользу продавца", async () => {
    const before = await ethers.provider.getBalance(seller.address);

    await escrow.connect(arbiter).releaseToSeller();

    const after = await ethers.provider.getBalance(seller.address);
    expect(after - before).to.equal(amount);
  });

  it("5. Гарант решает спор в пользу покупателя", async () => {
    const before = await ethers.provider.getBalance(buyer.address);

    await escrow.connect(arbiter).refundToBuyer();

    const after = await ethers.provider.getBalance(buyer.address);
    expect(after - before).to.equal(amount);
  });

  it("6. Посторонний не может вызвать функции", async () => {
    await expect(escrow.connect(stranger).releaseToSeller())
      .to.be.revertedWith("Not a participant");

    await expect(escrow.connect(stranger).refundToBuyer())
      .to.be.revertedWith("Not a participant");
  });

  it("7. Повторная выплата невозможна", async () => {
    await escrow.connect(buyer).releaseToSeller();

    await expect(escrow.connect(buyer).releaseToSeller())
      .to.be.revertedWith("Deal already closed");

    await expect(escrow.connect(arbiter).refundToBuyer())
      .to.be.revertedWith("Deal already closed");
  });

  it("8. getBalance показывает баланс контракта", async () => {
    expect(await escrow.getBalance()).to.equal(amount);
    await escrow.connect(buyer).releaseToSeller();
    expect(await escrow.getBalance()).to.equal(0n);
  });
});