pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //
  
  // Tracking token holders with non-zero balance
  address[] private holders; // 1-indexed list (holders[0] is unused)
  mapping (address => uint256) private holderIndex; // Maps address to index (0 if not a holder)
  
  // Tracking approvals for transferFrom
  mapping (address => mapping (address => uint256)) private _allowance;
  
  // Tracking withdrawable dividends for each address
  mapping (address => uint256) private _withdrawableDividends;

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return _allowance[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    _transfer(msg.sender, to, value);
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    _allowance[msg.sender][spender] = value;
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(_allowance[from][msg.sender] >= value, "Allowance exceeded");
    _allowance[from][msg.sender] = _allowance[from][msg.sender].sub(value);
    _transfer(from, to, value);
    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "Mint value must be greater than 0");
    balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
    totalSupply = totalSupply.add(msg.value);
    _addToHolders(msg.sender);
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);
    _removeFromHolders(msg.sender);
    dest.transfer(amount);
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return holders.length - 1; // Subtract 1 because holders[0] is unused
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index < 1 || index >= holders.length) {
      return address(0);
    }
    return holders[index];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "Dividend value must be greater than 0");
    require(totalSupply > 0, "No tokens in circulation");
    
    // Distribute dividend to all current token holders
    for (uint256 i = 1; i < holders.length; i++) {
      address holder = holders[i];
      uint256 dividend = balanceOf[holder].mul(msg.value).div(totalSupply);
      _withdrawableDividends[holder] = _withdrawableDividends[holder].add(dividend);
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return _withdrawableDividends[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = _withdrawableDividends[msg.sender];
    _withdrawableDividends[msg.sender] = 0;
    dest.transfer(amount);
  }

  // Internal helper functions

  function _transfer(address from, address to, uint256 value) internal {
    require(balanceOf[from] >= value, "Insufficient balance");
    
    balanceOf[from] = balanceOf[from].sub(value);
    balanceOf[to] = balanceOf[to].add(value);
    
    // Update holders list
    if (balanceOf[from] == 0) {
      _removeFromHolders(from);
    }
    
    if (value > 0) {
      _addToHolders(to);
    }
  }

  function _addToHolders(address account) internal {
    // Initialize holders array with dummy element at index 0 if needed
    if (holders.length == 0) {
      holders.push(address(0));
    }
    
    // Only add if not already in list and has non-zero balance
    if (holderIndex[account] == 0 && balanceOf[account] > 0) {
      holders.push(account);
      holderIndex[account] = holders.length - 1;
    }
  }

  function _removeFromHolders(address account) internal {
    // Only remove if in the list (not at index 0, which is the dummy)
    if (holderIndex[account] != 0) {
      uint256 index = holderIndex[account];
      address lastHolder = holders[holders.length - 1];
      
      // Swap with last element and pop
      holders[index] = lastHolder;
      holderIndex[lastHolder] = index;
      holders.pop();
      
      // Mark account as not in list
      holderIndex[account] = 0;
    }
  }
}