const FreelancerEscrow = artifacts.require('./contracts/FreelancerEscrow.sol');
const PaymentEscrow = artifacts.require('./contracts/PaymentEscrow.sol');
const ExpenseVerifier = artifacts.require('./contracts/ExpenseVerifier.sol');

require('dotenv').config();

module.exports = async function (deployer, network, accounts) {
  const treasuryAddress = process.env.TREASURY_ADDRESS;

  // Use the first account if treasury address is not set
  const treasury = treasuryAddress || accounts[0];

  console.log(`Deploying with treasury address: ${treasury}`);

  if (!treasury) {
    throw new Error("TREASURY_ADDRESS is missing in .env file");
  }

  // Deploy PaymentEscrow first since it depends on Treasury
  await deployer.deploy(PaymentEscrow, treasury);

  // Then deploy ExpenseVerifier
  await deployer.deploy(ExpenseVerifier);
};
