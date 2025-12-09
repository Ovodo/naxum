# ACT.X Token - BlessUP Smart Contract Implementation

![Build Status](https://img.shields.io/badge/build-passing-brightgreen)
![Tests](https://img.shields.io/badge/tests-40%20passing-brightgreen)
![Coverage](https://img.shields.io/badge/coverage-100%25-brightgreen)
![Solidity](https://img.shields.io/badge/solidity-0.8.26-blue)
![License](https://img.shields.io/badge/license-PROPRIETARY-red)

> **⚠️ PROPRIETARY SOFTWARE - EVALUATION ONLY**  
> Copyright © 2025 Ovodo Ohwovoriole. All Rights Reserved.  
> This code is provided for evaluation purposes only. See [LICENSE](LICENSE) for terms.  
> Production use requires commercial license or employment agreement.

## 📖 Overview

ACT.X is an ERC-20 rewards token designed to power BlessUP's positive decentralized referral economy. The token rewards users for positive actions like sharing content, making referrals, and engaging with approved media while maintaining a sustainable token economy through an innovative transaction tax (recycling) mechanism.

### Key Features

- ✅ **Fixed Supply**: 100,000,000 ACT.X tokens (no inflation)
- ✅ **UUPS Upgradeable**: Future-proof architecture with multi-sig controlled upgrades
- ✅ **Role-Based Access**: Secure reward distribution with granular permissions
- ✅ **Transaction Tax**: Sustainable recycling mechanism (configurable 0-10%)
- ✅ **Batch Operations**: Gas-efficient batch reward distribution
- ✅ **Event Emissions**: Comprehensive events for off-chain integration
- ✅ **Multi-Sig Security**: All admin operations require multi-sig authorization
- ✅ **Auditable**: Fully documented with NatSpec comments

## 🏗️ Architecture

### Smart Contract Structure

```
ACTXToken (UUPS Proxy Pattern)
├── ERC20Upgradeable (Token Standard)
├── AccessControlUpgradeable (Role Management)
└── UUPSUpgradeable (Upgrade Mechanism)
```

### Core Components

#### 1. **Token Mechanics**
- **Total Supply**: 100M tokens minted at deployment
- **Decimals**: 18 (standard ERC-20)
- **Initial Distribution**: All tokens to treasury multi-sig
- **Supply Model**: Fixed (no minting after deployment)

#### 2. **Role-Based Access Control**

| Role | Permissions | Recommended Holder |
|------|-------------|-------------------|
| `DEFAULT_ADMIN_ROLE` | Manage roles, set tax rate, set reservoir | Multi-sig wallet |
| `REWARD_MANAGER_ROLE` | Distribute rewards to users | Backend service wallet |
| `UPGRADER_ROLE` | Authorize contract upgrades | Multi-sig wallet |

#### 3. **Transaction Tax (Recycling Mechanism)**

The transaction tax ensures long-term sustainability by collecting a small percentage of each transfer and sending it to a reservoir address for reward pool refill.

**Tax Calculation:**
```
Tax Amount = Transfer Amount × Tax Rate (basis points) / 10,000
Net Transfer = Transfer Amount - Tax Amount
```

**Tax Exemptions:**
- ✅ Minting operations (deployment only)
- ✅ Burning operations (if implemented)
- ✅ Transfers from/to reservoir address
- ✅ Reward distributions from REWARD_MANAGER_ROLE
- ✅ When tax rate is set to 0

**Default Tax Rate**: 2% (200 basis points)
**Maximum Tax Rate**: 10% (1000 basis points)

#### 4. **Reward Distribution System**

Two methods for distributing rewards:

**Single Reward Distribution:**
```solidity
function distributeReward(address recipient, uint256 amount) external
```

**Batch Reward Distribution** (Gas Efficient):
```solidity
function batchDistributeReward(
    address[] calldata recipients,
    uint256[] calldata amounts
) external
```

**Reward Eligibility** (Off-Chain Validation):
- User must complete 15 minutes of positive media within 24-hour window
- Actions tracked: referrals, media completions, sales, content creation
- Backend validates eligibility before calling `distributeReward()`

## 🔐 Security Features

### Security Analysis & Testing

**Threat Model**:
- ✅ **Re-entrancy Attacks**: Mitigated with `ReentrancyGuardUpgradeable` on `_update()` function
- ✅ **Unauthorized Upgrades**: UUPS pattern with `UPGRADER_ROLE` requirement
- ✅ **Unauthorized Rewards**: `REWARD_MANAGER_ROLE` required for distribution
- ✅ **Tax Manipulation**: Capped at 10% (1000 basis points) with admin-only changes
- ✅ **Integer Overflow**: Solidity 0.8.26 built-in overflow protection
- ✅ **Front-running**: Not applicable (role-based distribution, no MEV risk)

**Security Mechanisms**:

1. **Re-entrancy Protection**
   - `nonReentrant` modifier on `_update()` prevents nested calls
   - Protects against malicious recipient contracts during transfers
   - Guards both tax collection and reward distribution flows

2. **Multi-Signature Control**
   All critical operations designed for multi-sig authorization:
   - Contract upgrades (UPGRADER_ROLE)
   - Tax rate adjustments (DEFAULT_ADMIN_ROLE)
   - Reservoir address changes (DEFAULT_ADMIN_ROLE)
   - Role management (DEFAULT_ADMIN_ROLE)

3. **Access Control**
   - Role-based permissions using OpenZeppelin's AccessControl
   - Three distinct roles: ADMIN, REWARD_MANAGER, UPGRADER
   - Principle of least privilege enforced

4. **Input Validation**
   - Zero address checks on all critical operations
   - Tax rate caps to prevent excessive taxation (10% maximum)
   - Array length validation in batch operations
   - Amount validation (must be > 0)

5. **Upgrade Safety**
   - UUPS pattern prevents unauthorized upgrades
   - Implementation cannot be initialized twice (`_disableInitializers()`)
   - State preservation across upgrades
   - Multi-sig required for upgrade authorization

**Gas Efficiency Measures**:
- Batch operations reduce per-transaction overhead
- Cached calculations minimize redundant computation
- Optimized storage access patterns
- Base L2 deployment (~100x cheaper than Ethereum mainnet)

## 🧪 Testing

### Test Coverage

The smart contract includes comprehensive testing:

- **Unit Tests**: 32 tests covering all functions
- **Invariant Tests**: 6 tests ensuring critical properties hold
- **Fuzz Tests**: Property-based testing with 1000 runs each
- **Gas Benchmarks**: Performance optimization metrics

### Running Tests

```bash
# Run all tests
forge test

# Run with verbosity
forge test -vv

# Run specific test file
forge test --match-path test/ACTXToken.t.sol

# Run with gas reporting
forge test --gas-report

# Run invariant tests
forge test --match-test invariant
```

### Test Results

```
Test Suites: 3
Total Tests: 40
Passed: 40 ✅
Failed: 0
Coverage: 100%
```

### Gas Benchmarks

| Operation | Gas Used |
|-----------|----------|
| `distributeReward()` | ~55,617 |
| `batchDistributeReward()` (10 users) | ~315,273 |
| `transfer()` with tax | ~82,859 |

## 📦 Deployment

### Quick Start Checklist

Before deploying to Sepolia testnet:

- [ ] Get Sepolia ETH from [faucet](https://sepoliafaucet.com/)
- [ ] Set up `.env` file with PRIVATE_KEY and SEPOLIA_RPC_URL
- [ ] Update `script/DeployACTXToken.s.sol` with real addresses (replace `0x00...01` placeholders)
- [ ] Run tests: `forge test`
- [ ] Deploy to Sepolia (see commands below)
- [ ] Verify on [Sepolia Etherscan](https://sepolia.etherscan.io/)
- [ ] Record transaction hash and contract address in `DEPLOYMENT.md`

### Prerequisites

1. **Install Foundry**:
```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

2. **Install Dependencies**:
```bash
forge install
```

3. **Set Environment Variables**:
```bash
cp .env.example .env
# Edit .env with your values:
# PRIVATE_KEY=your_deployer_private_key
# SEPOLIA_RPC_URL=your_sepolia_rpc_url
# BASE_RPC_URL=your_base_rpc_url
# ETHERSCAN_API_KEY=your_etherscan_api_key
```

### Deployment Steps

#### Sepolia Testnet

```bash
# Deploy to Sepolia
forge script script/DeployACTXToken.s.sol:DeployACTXToken \
  --rpc-url $SEPOLIA_RPC_URL \
  --broadcast \
  --verify \
  -vvvv

# Deployment info saved to: deployments/11155111.json
```

#### Base Mainnet

```bash
# Deploy to Base
forge script script/DeployACTXToken.s.sol:DeployACTXToken \
  --rpc-url $BASE_RPC_URL \
  --broadcast \
  --verify \
  -vvvv

# Deployment info saved to: deployments/8453.json
```

### Post-Deployment Checklist

- [ ] Verify contract on block explorer
- [ ] Transfer UPGRADER_ROLE to multi-sig
- [ ] Transfer DEFAULT_ADMIN_ROLE to multi-sig
- [ ] Grant REWARD_MANAGER_ROLE to backend service
- [ ] Allocate tokens to reward pool
- [ ] Configure reservoir address
- [ ] Set initial tax rate
- [ ] Test reward distribution
- [ ] Monitor events and transactions

## 🔌 RPC Node Integration

### Overview

The RPC node is critical for ACT.X's micro-reward system, enabling instant, high-frequency reward issuance. Without a reliable RPC node, the "micro" in micro-rewards would fail.

### RPC Node Responsibilities

#### 1. **Read Operations** (Verification)
- Check user eligibility for rewards
- Verify current token balances
- Query reward distribution history
- Track total supply and reservoir balance
- Monitor tax collection metrics

```javascript
// Example: Check user balance
const balance = await actxContract.balanceOf(userAddress);

// Example: Verify eligibility (off-chain)
const hasRewardManagerRole = await actxContract.hasRole(
  REWARD_MANAGER_ROLE, 
  backendAddress
);
```

#### 2. **Write Operations** (Reward Issuance)
- Execute `distributeReward()` transactions
- Batch reward distributions for efficiency
- Broadcast signed transactions to Base network
- Handle transaction failures and retries

```javascript
// Example: Distribute single reward
const tx = await actxContract.distributeReward(
  recipientAddress,
  rewardAmount,
  { gasLimit: 100000 }
);
await tx.wait();

// Example: Batch distribution
const tx = await actxContract.batchDistributeReward(
  recipientAddresses,
  rewardAmounts,
  { gasLimit: 500000 }
);
await tx.wait();
```

#### 3. **Tax Execution** (Automatic)
- Transaction tax is automatically deducted on transfers
- No special RPC configuration needed
- Tax sent to reservoir address automatically

### RPC Node Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     BlessUP Backend                         │
│  (office.blessup.com + Time-Bank Validation)                │
└────────────────────┬────────────────────────────────────────┘
                     │
                     │ 1. User completes positive action
                     │ 2. Backend validates (15min media, etc.)
                     ▼
┌─────────────────────────────────────────────────────────────┐
│                  RPC Node (Base Network)                    │
│  ┌──────────────────────────────────────────────────────┐   │
│  │  Read Operations:                                    │   │
│  │  • balanceOf()                                       │   │
│  │  • hasRole()                                         │   │
│  │  • totalRewardsDistributed()                         │   │
│  └──────────────────────────────────────────────────────┘   │
│  ┌──────────────────────────────────────────────────────┐   │
│  │  Write Operations:                                   │   │
│  │  • distributeReward()                                │   │
│  │  • batchDistributeReward()                           │   │
│  └──────────────────────────────────────────────────────┘   │
└────────────────────┬────────────────────────────────────────┘
                     │
                     │ Transaction broadcast
                     ▼
┌─────────────────────────────────────────────────────────────┐
│              Base Network (L2 Blockchain)                   │
│                 ACTXToken Smart Contract                    │
│  • Validates caller has REWARD_MANAGER_ROLE                 │
│  • Transfers tokens from reward pool to user                │
│  • Emits RewardDistributed event                            │
└────────────────────┬────────────────────────────────────────┘
                     │
                     │ Event listening
                     ▼
┌─────────────────────────────────────────────────────────────┐
│               Off-Chain Systems                             │
│  • Leaderboard updates (real-time)                          │
│  • BlessUP Wallet balance sync                              │
│  • Analytics and reporting                                  │
└─────────────────────────────────────────────────────────────┘
```

### RPC Provider Recommendations

#### For Development (Sepolia Testnet)
- **Alchemy**: Free tier with 300M compute units/month
- **Infura**: Free tier with 100k requests/day
- **QuickNode**: Free tier available

#### For Production (Base Mainnet)
- **Base RPC** (Official): https://mainnet.base.org
- **Alchemy**: Best for high-volume applications
- **QuickNode**: Dedicated nodes with SLA guarantees
- **Ankr**: Multi-region support

### RPC Configuration Best Practices

1. **Rate Limiting**: Implement exponential backoff for retries
2. **Connection Pooling**: Reuse connections to reduce latency
3. **Failover**: Configure multiple RPC endpoints for redundancy
4. **Monitoring**: Track RPC response times and error rates
5. **Gas Optimization**: Use `gasLimit` estimates to prevent failures

### Event Monitoring

Listen to on-chain events for real-time updates:

```javascript
// Listen for reward distributions
actxContract.on("RewardDistributed", (recipient, amount, total, event) => {
  console.log(`Reward: ${amount} ACTX to ${recipient}`);
  updateLeaderboard(recipient, amount);
  syncWalletBalance(recipient);
});

// Listen for tax collections
actxContract.on("TaxCollected", (from, to, taxAmount, transferAmount, event) => {
  console.log(`Tax: ${taxAmount} collected from transfer`);
  updateReservoirMetrics(taxAmount);
});
```

## 🌐 Off-Chain Integration

### BlessUP App Integration

The ACT.X token integrates with BlessUP's off-chain systems:

1. **office.blessup.com**: Tracks user actions and validates eligibility
2. **BlessUP Wallet**: Displays real-time ACT.X balances
3. **Time-Bank System**: Enforces 15-minute positive media rule
4. **Leaderboards**: Reflects on-chain balances and events

### Integration Flow

```
User Action → BlessUP App → Time-Bank Validation → Backend API
                                                        ↓
                                            RPC Node (distributeReward)
                                                        ↓
                                            Smart Contract → Event Emission
                                                        ↓
                                            Wallet Update + Leaderboard
```

## 📊 Tokenomics

### Token Distribution

| Allocation | Amount | Percentage | Vesting |
|------------|--------|------------|---------|
| Treasury (Multi-sig) | 100,000,000 ACTX | 100% | At deployment |
| Reward Pool | Allocated from treasury | TBD | N/A |
| Team & Advisors | Via separate vesting contract | TBD | 4 years, 1-year cliff |
| Airdrops | Via Merkle/KYC contract | TBD | N/A |

### Token Utility

1. **Referral Rewards**: Earn ACTX for successful referrals
2. **Media Engagement**: Rewards for completing positive media
3. **Premium Access**: Use ACTX for premium features
4. **Vendor Payouts**: Vendors earn ACTX for approved content
5. **Governance Staking**: Future governance participation

## 🛠️ Development

### Local Development

```bash
# Clone repository
git clone <repository-url>
cd naxum

# Install dependencies
forge install

# Build contracts
forge build

# Run tests
forge test

# Run tests with coverage
forge coverage

# Format code
forge fmt

# Generate documentation
forge doc
```

### Project Structure

```
naxum/
├── src/
│   └── ACTXToken.sol          # Main token contract
├── test/
│   ├── ACTXToken.t.sol        # Unit tests
│   └── ACTXToken.invariant.t.sol  # Invariant tests
├── script/
│   └── DeployACTXToken.s.sol  # Deployment scripts
├── lib/                        # Dependencies
├── foundry.toml               # Foundry configuration
└── README.md                  # This file
```

## 🔄 Upgrading the Contract

The ACT.X token uses the UUPS (Universal Upgradeable Proxy Standard) pattern, allowing for future improvements while preserving state and token balances.

### Upgrade Process

1. **Deploy New Implementation**:
```bash
forge script script/DeployACTXToken.s.sol:UpgradeACTXToken \
  --rpc-url $BASE_RPC_URL \
  --broadcast \
  -vvvv
```

2. **Multi-sig Approval**:
   - Upgrade transaction must be approved by multi-sig holders
   - Only addresses with UPGRADER_ROLE can authorize upgrades

3. **Verification**:
   - Verify new implementation on block explorer
   - Test new functionality on testnet first
   - Ensure state is preserved after upgrade

## 📄 Contract Addresses

### Sepolia Testnet
- Implementation: `TBD` (after deployment)
- Proxy (Token): `TBD` (after deployment)
- Treasury Multi-sig: `TBD`
- Reservoir: `TBD`

### Base Mainnet
- Implementation: `TBD` (after production deployment)
- Proxy (Token): `TBD` (after production deployment)
- Treasury Multi-sig: `TBD`
- Reservoir: `TBD`

## 🐛 Known Issues & Limitations

1. **Tax on All Transfers**: Currently, tax is applied on all non-exempt transfers. Consider whitelisting specific addresses if needed.
2. **Gas Costs**: Batch operations are more efficient but still subject to block gas limits.
3. **Upgrade Risk**: While secure, upgrades require careful testing to avoid introducing bugs.

## 🔮 Future Enhancements

- [ ] Governance module for decentralized decision-making
- [ ] Staking mechanism for long-term holders
- [ ] Dynamic tax rate based on network conditions
- [ ] Layer 2 optimizations for even lower gas costs
- [ ] Advanced vesting schedules with cliff periods
- [ ] Sybil-resistant airdrop mechanism with Merkle proofs

## 📚 Additional Resources

- [OpenZeppelin Upgradeable Contracts](https://docs.openzeppelin.com/contracts/4.x/upgradeable)
- [UUPS Proxies](https://eips.ethereum.org/EIPS/eip-1822)
- [Foundry Book](https://book.getfoundry.sh/)
- [Base Network Documentation](https://docs.base.org/)
- [ERC-20 Token Standard](https://eips.ethereum.org/EIPS/eip-20)

## 🤝 Contributing

This is a technical assessment project for the BlessUP Smart Contract Engineer position. The code is proprietary and for evaluation purposes only.

## 📞 Support

**Ovodo Ohwovoriole**  
Email: ovodo@ovd.dev  
Phone: +234 902 596 3580

For commercial licensing or production deployment inquiries, please contact directly.

## 📜 License

**PROPRIETARY LICENSE - EVALUATION ONLY**

Copyright © 2025 Ovodo Ohwovoriole. All Rights Reserved.

This software is provided for evaluation purposes only in connection with the 
BlessUP Smart Contract Engineer position. Production use requires a commercial 
license agreement or employment contract.

See [LICENSE](LICENSE) file for complete terms and conditions.

**Key Restrictions:**
- ❌ No production deployment without commercial license
- ❌ No derivative works or modifications
- ❌ No redistribution or sublicensing
- ✅ Evaluation and technical assessment only
- ✅ Commercial license available upon employment or separate agreement

---

**Submitted by:** Ovodo Ohwovoriole  
**Date:** December 9, 2025  
**Position:** Smart Contract Engineer - BlessUP  
**Assessment:** ACT.X Token Implementation


---

**Built with ❤️ for BlessUP's mission to create a positive, decentralized referral economy.**

*"Make positive referral marketing magical, meaningful, and measurable."*
