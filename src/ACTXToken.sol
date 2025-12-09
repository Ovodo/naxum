// SPDX-License-Identifier: PROPRIETARY
// Copyright (c) 2025 Ovodo Ohwovoriole. All Rights Reserved.
// See LICENSE file for terms.
pragma solidity ^0.8.26;

import "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";

/**
 * @title ACTXToken
 * @author Ovodo Ohwovoriole
 * @notice The ACT.X Token - Rewards Token for Positive Action Economy
 * @dev UUPS Upgradeable ERC-20 token with:
 *      - Fixed supply of 100M tokens
 *      - Role-based reward distribution
 *      - Transaction tax (recycling) mechanism
 *      - Multi-sig controlled upgrades and admin functions
 *      - Event emissions for off-chain integration
 *
 * Key Features:
 * - Total Supply: 100,000,000 ACT.X (fixed at deployment)
 * - Reward Manager Role: Can distribute rewards from allocated pool
 * - Transaction Tax: Configurable tax rate (in basis points) on transfers
 * - Reservoir: Destination address for collected taxes (for reward refill)
 * - Upgradeable: UUPS pattern with multi-sig authorization
 *
 * Security:
 * - All privileged operations require specific roles
 * - Admin operations designed for multi-sig wallet control
 * - Zero address validations on critical operations
 * - Tax rate capped at reasonable maximum (10%)
 */
contract ACTXToken is
    Initializable,
    ERC20Upgradeable,
    AccessControlUpgradeable,
    UUPSUpgradeable,
    ReentrancyGuardUpgradeable
{
    /// @notice Role identifier for reward distribution managers
    bytes32 public constant REWARD_MANAGER_ROLE = keccak256("REWARD_MANAGER_ROLE");
    
    /// @notice Role identifier for upgrade authorization
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");

    /// @notice Fixed total supply of ACT.X tokens (100 million with 18 decimals)
    uint256 public constant TOTAL_SUPPLY = 100_000_000 * 10**18;

    /// @notice Maximum tax rate (10% = 1000 basis points) to prevent excessive taxation
    uint256 public constant MAX_TAX_RATE_BASIS_POINTS = 1000;

    /// @notice Transaction tax rate in basis points (e.g., 200 = 2%)
    uint256 private _taxRateBasisPoints;

    /// @notice Address where transaction taxes are collected for reward pool refill
    address private _reservoirAddress;

    /// @notice Tracks total rewards distributed for analytics
    uint256 private _totalRewardsDistributed;

    /// @notice Tracks total tax collected for transparency
    uint256 private _totalTaxCollected;

    // Events for off-chain integration and monitoring

    /**
     * @notice Emitted when rewards are distributed to a user
     * @param recipient Address receiving the reward
     * @param amount Amount of tokens rewarded
     * @param totalDistributed Cumulative total rewards distributed
     */
    event RewardDistributed(
        address indexed recipient,
        uint256 amount,
        uint256 totalDistributed
    );

    /**
     * @notice Emitted when transaction tax is collected
     * @param from Address sending tokens
     * @param to Address receiving tokens
     * @param taxAmount Amount of tax collected
     * @param transferAmount Net amount transferred after tax
     */
    event TaxCollected(
        address indexed from,
        address indexed to,
        uint256 taxAmount,
        uint256 transferAmount
    );

    /**
     * @notice Emitted when tax rate is updated
     * @param oldRate Previous tax rate in basis points
     * @param newRate New tax rate in basis points
     * @param updatedBy Address that updated the rate
     */
    event TaxRateUpdated(
        uint256 oldRate,
        uint256 newRate,
        address indexed updatedBy
    );

    /**
     * @notice Emitted when reservoir address is updated
     * @param oldReservoir Previous reservoir address
     * @param newReservoir New reservoir address
     * @param updatedBy Address that updated the reservoir
     */
    event ReservoirUpdated(
        address indexed oldReservoir,
        address indexed newReservoir,
        address indexed updatedBy
    );

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the ACT.X Token contract
     * @dev This replaces the constructor for upgradeable contracts
     * @param treasury Address of the multi-sig treasury to receive initial supply
     * @param reservoir Initial reservoir address for tax collection
     * @param initialTaxRate Initial tax rate in basis points (e.g., 200 = 2%)
     */
    function initialize(
        address treasury,
        address reservoir,
        uint256 initialTaxRate
    ) public initializer {
        require(treasury != address(0), "ACTXToken: treasury is zero address");
        require(reservoir != address(0), "ACTXToken: reservoir is zero address");
        require(
            initialTaxRate <= MAX_TAX_RATE_BASIS_POINTS,
            "ACTXToken: tax rate exceeds maximum"
        );

        __ERC20_init("ACT.X Token", "ACTX");
        __AccessControl_init();
        __UUPSUpgradeable_init();
        __ReentrancyGuard_init();

        // Grant roles to the treasury (expected to be multi-sig)
        _grantRole(DEFAULT_ADMIN_ROLE, treasury);
        _grantRole(UPGRADER_ROLE, treasury);
        _grantRole(REWARD_MANAGER_ROLE, treasury);

        // Set initial tax configuration
        _taxRateBasisPoints = initialTaxRate;
        _reservoirAddress = reservoir;

        // Mint total supply to treasury
        _mint(treasury, TOTAL_SUPPLY);

        emit TaxRateUpdated(0, initialTaxRate, msg.sender);
        emit ReservoirUpdated(address(0), reservoir, msg.sender);
    }

    /**
     * @notice Distribute rewards to a user from the reward pool
     * @dev Only callable by addresses with REWARD_MANAGER_ROLE
     *      This function is called by the off-chain backend after validating:
     *      - 15 minutes of positive media consumption
     *      - Eligible reward activities (referrals, media, sales, etc.)
     * @param recipient Address to receive the reward
     * @param amount Amount of ACT.X tokens to distribute
     */
    function distributeReward(
        address recipient,
        uint256 amount
    ) external onlyRole(REWARD_MANAGER_ROLE) {
        require(recipient != address(0), "ACTXToken: recipient is zero address");
        require(amount > 0, "ACTXToken: amount must be greater than zero");

        // Transfer from the caller (typically the reward pool holder)
        _transfer(msg.sender, recipient, amount);

        _totalRewardsDistributed += amount;

        emit RewardDistributed(recipient, amount, _totalRewardsDistributed);
    }

    /**
     * @notice Batch distribute rewards to multiple users
     * @dev Gas-efficient batch operation for reward distribution
     * @param recipients Array of addresses to receive rewards
     * @param amounts Array of reward amounts corresponding to each recipient
     */
    function batchDistributeReward(
        address[] calldata recipients,
        uint256[] calldata amounts
    ) external onlyRole(REWARD_MANAGER_ROLE) {
        require(
            recipients.length == amounts.length,
            "ACTXToken: arrays length mismatch"
        );
        require(recipients.length > 0, "ACTXToken: empty arrays");

        for (uint256 i = 0; i < recipients.length; i++) {
            require(recipients[i] != address(0), "ACTXToken: recipient is zero address");
            require(amounts[i] > 0, "ACTXToken: amount must be greater than zero");

            _transfer(msg.sender, recipients[i], amounts[i]);
            _totalRewardsDistributed += amounts[i];

            emit RewardDistributed(recipients[i], amounts[i], _totalRewardsDistributed);
        }
    }

    /**
     * @notice Set the transaction tax rate
     * @dev Only callable by DEFAULT_ADMIN_ROLE (multi-sig)
     * @param newTaxRate New tax rate in basis points (10000 = 100%)
     */
    function setTaxRate(uint256 newTaxRate) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(
            newTaxRate <= MAX_TAX_RATE_BASIS_POINTS,
            "ACTXToken: tax rate exceeds maximum"
        );

        uint256 oldRate = _taxRateBasisPoints;
        _taxRateBasisPoints = newTaxRate;

        emit TaxRateUpdated(oldRate, newTaxRate, msg.sender);
    }

    /**
     * @notice Set the reservoir address where taxes are collected
     * @dev Only callable by DEFAULT_ADMIN_ROLE (multi-sig)
     * @param newReservoir New reservoir address
     */
    function setReservoirAddress(address newReservoir) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newReservoir != address(0), "ACTXToken: reservoir is zero address");

        address oldReservoir = _reservoirAddress;
        _reservoirAddress = newReservoir;

        emit ReservoirUpdated(oldReservoir, newReservoir, msg.sender);
    }

    /**
     * @notice Get current tax rate in basis points
     * @return Current tax rate (e.g., 200 = 2%)
     */
    function taxRateBasisPoints() external view returns (uint256) {
        return _taxRateBasisPoints;
    }

    /**
     * @notice Get current reservoir address
     * @return Current reservoir address
     */
    function reservoirAddress() external view returns (address) {
        return _reservoirAddress;
    }

    /**
     * @notice Get total rewards distributed since deployment
     * @return Total amount of rewards distributed
     */
    function totalRewardsDistributed() external view returns (uint256) {
        return _totalRewardsDistributed;
    }

    /**
     * @notice Get total tax collected since deployment
     * @return Total amount of tax collected
     */
    function totalTaxCollected() external view returns (uint256) {
        return _totalTaxCollected;
    }

    /**
     * @notice Calculate tax amount for a given transfer amount
     * @param amount Transfer amount before tax
     * @return Tax amount to be deducted
     */
    function calculateTax(uint256 amount) public view returns (uint256) {
        if (_taxRateBasisPoints == 0) {
            return 0;
        }
        return (amount * _taxRateBasisPoints) / 10000;
    }

    /**
     * @notice Override _update to implement transaction tax mechanism
     * @dev Deducts tax on transfers (except minting/burning) and sends to reservoir
     *      Tax is NOT applied when:
     *      - Minting (from == address(0))
     *      - Burning (to == address(0))
     *      - Transfers from/to reservoir (to prevent tax loops)
     *      - Transfers from reward manager (reward distributions should not be taxed)
     * @param from Source address
     * @param to Destination address
     * @param value Amount to transfer
     */
    function _update(
        address from,
        address to,
        uint256 value
    ) internal virtual override nonReentrant {
        // Skip tax on minting, burning, or reservoir/reward manager operations
        bool isMinting = from == address(0);
        bool isBurning = to == address(0);
        bool isReservoirOperation = from == _reservoirAddress || to == _reservoirAddress;
        bool isRewardDistribution = hasRole(REWARD_MANAGER_ROLE, from);

        if (isMinting || isBurning || isReservoirOperation || isRewardDistribution || _taxRateBasisPoints == 0) {
            // No tax applied
            super._update(from, to, value);
        } else {
            // Calculate and apply tax
            uint256 taxAmount = calculateTax(value);
            uint256 netAmount = value - taxAmount;

            // Transfer tax to reservoir
            if (taxAmount > 0) {
                super._update(from, _reservoirAddress, taxAmount);
                _totalTaxCollected += taxAmount;
            }

            // Transfer remaining amount to recipient
            super._update(from, to, netAmount);

            emit TaxCollected(from, to, taxAmount, netAmount);
        }
    }

    /**
     * @notice Authorize contract upgrades
     * @dev Only callable by addresses with UPGRADER_ROLE (multi-sig)
     * @param newImplementation Address of the new implementation contract
     */
    function _authorizeUpgrade(
        address newImplementation
    ) internal override onlyRole(UPGRADER_ROLE) {
        require(newImplementation != address(0), "ACTXToken: implementation is zero address");
    }

    /**
     * @notice Check if contract supports an interface
     * @dev Override required by Solidity for multiple inheritance
     * @param interfaceId Interface identifier to check
     * @return True if interface is supported
     */
    function supportsInterface(
        bytes4 interfaceId
    ) public view override(AccessControlUpgradeable) returns (bool) {
        return super.supportsInterface(interfaceId);
    }
}
