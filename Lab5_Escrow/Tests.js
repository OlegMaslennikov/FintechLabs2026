const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("Escrow", function () {
  let Escrow, escrow;
  let buyer, seller, guarantor, stranger;
  const DEPOSIT = ethers.parseEther("1");

  beforeEach(async function () {
    [buyer, seller, guarantor, stranger] = await ethers.getSigners();
    Escrow = await ethers.getContractFactory("Escrow");
    escrow = await Escrow.connect(buyer).deploy(seller.address, guarantor.address, {
      value: DEPOSIT,
    });
    await escrow.waitForDeployment();
  });

  it("Депозит: контракт создан с балансом и верными участниками", async function () {
    expect(await escrow.buyer()).to.equal(buyer.address);
    expect(await escrow.seller()).to.equal(seller.address);
    expect(await escrow.guarantor()).to.equal(guarantor.address);
    expect(await escrow.amount()).to.equal(DEPOSIT);
    expect(await escrow.getBalance()).to.equal(DEPOSIT);
    expect(await escrow.getStatus()).to.equal(false);
  });

  it("Депозит: нельзя создать без средств", async function () {
    await expect(
      Escrow.connect(buyer).deploy(seller.address, guarantor.address, { value: 0 })
    ).to.be.revertedWithCustomError(Escrow, "ZeroAmount");
  });

  it("Перевод продавцу: покупатель переводит средства", async function () {
    const before = await ethers.provider.getBalance(seller.address);
    await expect(escrow.connect(buyer).releaseToSeller())
      .to.emit(escrow, "FundsReleasedToSeller")
      .withArgs(buyer.address, DEPOSIT);

    const after = await ethers.provider.getBalance(seller.address);
    expect(after - before).to.equal(DEPOSIT);
    expect(await escrow.getBalance()).to.equal(0n);
    expect(await escrow.getStatus()).to.equal(true);
  });

  it("Перевод продавцу: гарант тоже может перевести", async function () {
    await expect(escrow.connect(guarantor).releaseToSeller()).to.emit(
      escrow,
      "FundsReleasedToSeller"
    );
    expect(await escrow.getBalance()).to.equal(0n);
  });

  it("Перевод продавцу: продавец не может вызвать releaseToSeller", async function () {
    await expect(escrow.connect(seller).releaseToSeller()).to.be.revertedWithCustomError(
      escrow,
      "NotAuthorized"
    );
  });

  it("Нельзя перевести дважды", async function () {
    await escrow.connect(buyer).releaseToSeller();
    await expect(escrow.connect(buyer).releaseToSeller()).to.be.revertedWithCustomError(
      escrow,
      "AlreadyCompleted"
    );
    await expect(escrow.connect(guarantor).refundToBuyer()).to.be.revertedWithCustomError(
      escrow,
      "AlreadyCompleted"
    );
  });

  it("Возврат: продавец возвращает средства покупателю", async function () {
    const before = await ethers.provider.getBalance(buyer.address);
    const tx = await escrow.connect(seller).refundToBuyer();
    const receipt = await tx.wait();
    const gasCost = receipt.gasUsed * receipt.gasPrice;

    const after = await ethers.provider.getBalance(buyer.address);
    expect(after + gasCost - before).to.equal(DEPOSIT);
    expect(await escrow.getBalance()).to.equal(0n);
    expect(await escrow.getStatus()).to.equal(true);
  });

  it("Возврат: гарант тоже может вернуть средства", async function () {
    await expect(escrow.connect(guarantor).refundToBuyer()).to.emit(
      escrow,
      "FundsRefundedToBuyer"
    );
  });

  it("Возврат: покупатель не может вызвать refundToBuyer", async function () {
    await expect(escrow.connect(buyer).refundToBuyer()).to.be.revertedWithCustomError(
      escrow,
      "NotAuthorized"
    );
  });

  it("Спор: гарант решает в пользу продавца", async function () {
    await expect(escrow.connect(guarantor).releaseToSeller()).to.emit(
      escrow,
      "FundsReleasedToSeller"
    );
    expect(await escrow.getBalance()).to.equal(0n);
  });

  it("Спор: гарант решает в пользу покупателя", async function () {
    await expect(escrow.connect(guarantor).refundToBuyer()).to.emit(
      escrow,
      "FundsRefundedToBuyer"
    );
    expect(await escrow.getBalance()).to.equal(0n);
  });

  it("Посторонний не может вызвать releaseToSeller", async function () {
    await expect(escrow.connect(stranger).releaseToSeller()).to.be.revertedWithCustomError(
      escrow,
      "NotAuthorized"
    );
  });

  it("Посторонний не может вызвать refundToBuyer", async function () {
    await expect(escrow.connect(stranger).refundToBuyer()).to.be.revertedWithCustomError(
      escrow,
      "NotAuthorized"
    );
  });

  it("getBalance показывает актуальный баланс до и после сделки", async function () {
    expect(await escrow.getBalance()).to.equal(DEPOSIT);
    await escrow.connect(guarantor).releaseToSeller();
    expect(await escrow.getBalance()).to.equal(0n);
  });
});
