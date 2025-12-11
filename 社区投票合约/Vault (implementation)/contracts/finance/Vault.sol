// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {IERC20, SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import "./interfaces/IVault.sol";

contract Vault is IVault, Initializable, UUPSUpgradeable, OwnableUpgradeable, ReentrancyGuardUpgradeable {
    using SafeERC20 for IERC20;

    mapping(address => bool) public authorizedModules;
    mapping(address => string) public moduleNames;

    address[] private _moduleList;

    address public timelock;

    event ModuleAdded(address indexed module, string name);
    event ModuleRemoved(address indexed module, string name);
    event FundsReceived(address indexed token, address indexed from, uint256 amount);
    event TimelockUpdated(address indexed oldTimelock, address indexed newTimelock);

    error ZeroAddress();
    error NotAuthorized();
    error TransferFailed();
    error ModuleAlreadyExists();
    error ModuleNotFound();

    modifier onlyModule() {
        if (!authorizedModules[msg.sender]) revert NotAuthorized();
        _;
    }

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize() public initializer {
        __UUPSUpgradeable_init();
        __Ownable_init(_msgSender());
        __ReentrancyGuard_init();
    }

    receive() external payable {
        emit FundsReceived(address(0), msg.sender, msg.value);
    }

    function receiveToken(address token, uint256 amount) external nonReentrant {
        if (token == address(0)) revert ZeroAddress();

        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        emit FundsReceived(token, msg.sender, amount);
    }

    function addModule(address module, string calldata name) external onlyOwner {
        if (module == address(0)) revert ZeroAddress();
        if (authorizedModules[module]) revert ModuleAlreadyExists();

        authorizedModules[module] = true;
        moduleNames[module] = name;
        _moduleList.push(module);

        emit ModuleAdded(module, name);
    }

    function removeModule(address module) external onlyOwner {
        if (!authorizedModules[module]) revert ModuleNotFound();

        string memory name = moduleNames[module];

        authorizedModules[module] = false;
        delete moduleNames[module];

        for (uint i = 0; i < _moduleList.length; i++) {
            if (_moduleList[i] == module) {
                _moduleList[i] = _moduleList[_moduleList.length - 1];
                _moduleList.pop();
                break;
            }
        }

        emit ModuleRemoved(module, name);
    }

    function moduleTransfer(address token, address to, uint256 amount) external onlyModule nonReentrant returns (bool success) {
        if (to == address(0)) revert ZeroAddress();

        if (token == address(0)) {
            (success, ) = to.call{value: amount}("");
            if (!success) revert TransferFailed();
        } else {
            IERC20(token).safeTransfer(to, amount);
            success = true;
        }

        emit ModuleTransfer(msg.sender, token, to, amount);
    }

    function getBalance(address token) external view returns (uint256) {
        if (token == address(0)) {
            return address(this).balance;
        }

        return IERC20(token).balanceOf(address(this));
    }

    function getModules() external view returns (address[] memory) {
        return _moduleList;
    }

    function getModuleCount() external view returns (uint256) {
        return _moduleList.length;
    }

    function isAuthorizedModule(address module) external view returns (bool) {
        return authorizedModules[module];
    }

    function owner() public view override(OwnableUpgradeable,IVault) returns (address) {
        return super.owner();
    }

    function emergencyWithdraw(address token, address to, uint256 amount) external onlyOwner {
        if (to == address(0)) revert ZeroAddress();

        if (token == address(0)) {
            (bool success, ) = to.call{value: amount}("");
            if (!success) revert TransferFailed();
        } else {
            IERC20(token).safeTransfer(to, amount);
        }
    }

    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {
    }
}
