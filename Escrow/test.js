const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("Escrow Contract", function () {
  let Escrow, escrow;
  let buyer, seller, arbiter, stranger;
  const depositAmount = ethers.parseEther("1.0");

  beforeEach(async function () {
    [buyer, seller, arbiter, stranger] = await ethers.getSigners();
    Escrow = await ethers.getContractFactory("Escrow");
    escrow = await Escrow.connect(buyer).deploy(seller.address, arbiter.address, {
      value: depositAmount,
    });
    await escrow.waitForDeployment();
  });

  it("1. Депозит средств покупателем при создании", async function () {
    expect(await escrow.buyer()).to.equal(buyer.address);
    expect(await escrow.seller()).to.equal(seller.address);
    expect(await escrow.arbiter()).to.equal(arbiter.address);
    expect(await escrow.getBalance()).to.equal(depositAmount);
    expect(await escrow.currentState()).to.equal(0); 
  });

  it("2. Успешный перевод средств продавцу (инициатор - покупатель)", async function () {
    await expect(() =>
      escrow.connect(buyer).releaseFunds()
    ).to.changeEtherBalances([escrow, seller], [-depositAmount, depositAmount]);

    expect(await escrow.getBalance()).to.equal(0);
    expect(await escrow.currentState()).to.equal(1);
  });

  it("3. Возврат средств покупателю (инициатор - продавец)", async function () {
    await expect(() =>
      escrow.connect(seller).refundBuyer()
    ).to.changeEtherBalances([escrow, buyer], [-depositAmount, depositAmount]);

    expect(await escrow.getBalance()).to.equal(0);
    expect(await escrow.currentState()).to.equal(2);
  });

  it("4. Решение спора гарантом в пользу продавца", async function () {
    await expect(() =>
      escrow.connect(arbiter).releaseFunds()
    ).to.changeEtherBalances([escrow, seller], [-depositAmount, depositAmount]);

    expect(await escrow.currentState()).to.equal(1);
  });

  it("5. Решение спора гарантом в пользу покупателя", async function () {
    await expect(() =>
      escrow.connect(arbiter).refundBuyer()
    ).to.changeEtherBalances([escrow, buyer], [-depositAmount, depositAmount]);

    expect(await escrow.currentState()).to.equal(2);
  });

  it("6. Защита от несанкционированного вызова сторонним адресом", async function () {
    await expect(
      escrow.connect(stranger).releaseFunds()
    ).to.be.revertedWith("Only buyer or arbiter can call this");

    await expect(
      escrow.connect(stranger).refundBuyer()
    ).to.be.revertedWith("Only seller or arbiter can call this");
  });

  it("7. Защита от повторного перевода средств", async function () {
    await escrow.connect(buyer).releaseFunds();

    await expect(
      escrow.connect(arbiter).releaseFunds()
    ).to.be.revertedWith("Invalid contract state");

    await expect(
      escrow.connect(arbiter).refundBuyer()
    ).to.be.revertedWith("Invalid contract state");
  });
});