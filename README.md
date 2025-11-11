# 🎮 P2P Wager System for eSports

A trustless peer-to-peer betting system built on Stacks blockchain for small-scale eSports matches. Create, accept, and resolve wagers without intermediaries! 🚀

## ✨ Features

- 🎯 **Trustless Betting**: Smart contract escrow eliminates counterparty risk
- ⚡ **Instant Settlement**: Winners receive payouts immediately upon resolution
- 📊 **Player Statistics**: Track wins, losses, and total wagered amounts
- 🕐 **Time Limits**: Automatic expiry prevents indefinite open wagers
- 🔒 **Emergency Controls**: Contract owner can resolve disputes if needed
- 💰 **Fair Payouts**: Winner takes all (2x original stake)

## 🚀 Quick Start

### Prerequisites
- [Clarinet CLI](https://github.com/hirosystems/clarinet) installed
- Stacks wallet with STX tokens

### Installation
```bash
git clone <repository-url>
cd P2P-Wager-System-for-eSports
clarinet check
```

## 📋 Usage Guide

### Creating a Wager 🎲
```clarity
(contract-call? .P2P-Wager-System-for-eSports create-wager u1000000 "Best of 3 CS:GO match" u144)
```
- `amount`: Stake in microSTX (u1000000 = 1 STX)  
- `description`: Match description (max 256 chars)
- `expiry-blocks`: Blocks until wager expires

### Accepting a Wager ✅
```clarity
(contract-call? .P2P-Wager-System-for-eSports accept-wager u0)
```
- `wager-id`: ID of the wager to accept
- Must stake equal amount as creator

### Resolving a Wager 🏆
```clarity
(contract-call? .P2P-Wager-System-for-eSports resolve-wager u0 true)
```
- `wager-id`: ID of completed wager
- `winner-is-creator`: `true` if creator won, `false` if opponent won
- Either participant can call this function

### Canceling Unaccepted Wagers ❌
```clarity
(contract-call? .P2P-Wager-System-for-eSports cancel-wager u0)
```
- Only creators can cancel their own unaccepted wagers
- Full refund provided

## 📊 Read-Only Functions

### Get Wager Details 🔍
```clarity
(contract-call? .P2P-Wager-System-for-eSports get-wager u0)
```

### Check Player Stats 📈
```clarity
(contract-call? .P2P-Wager-System-for-eSports get-user-stats 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### View Contract Balance 💎
```clarity
(contract-call? .P2P-Wager-System-for-eSports get-contract-balance)
```

## 🛡️ Security Features

- **Escrow Protection**: Funds locked in contract until resolution
- **Participation Validation**: Only wager participants can resolve
- **Expiry Mechanism**: Prevents eternally open wagers  
- **Emergency Resolution**: Contract owner can resolve disputes
- **Double-spend Prevention**: Atomic operations ensure consistency

## 📊 Data Structures

### Wager Object
```clarity
{
  creator: principal,
  opponent: (optional principal),
  amount: uint,
  description: (string-ascii 256),
  expiry-height: uint,
  is-resolved: bool,
  winner: (optional principal),
  created-at: uint
}
```

### User Stats
```clarity
{
  total-wagers: uint,
  wins: uint,
  losses: uint,
  total-wagered: uint
}
```

## ⚠️ Error Codes

- `100`: Unauthorized operation
- `101`: Wager not found  
- `102`: Wager already accepted
- `103`: Insufficient funds
- `104`: Wager expired
- `105`: Not a participant
- `106`: Already resolved
- `107`: Cannot accept own wager
- `108`: Wager is active

## 🧪 Testing

```bash
clarinet test
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📄 License

MIT License - feel free to use in your own projects!

## 🎯 Roadmap

- [ ] Multi-asset support (other tokens)
- [ ] Tournament bracket system
- [ ] Reputation scoring
- [ ] Oracle integration for automated results
- [ ] Mobile app interface

---

Built with ❤️ on Stacks blockchain 🟠
