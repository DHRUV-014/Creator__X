CreatorX

AI-Powered SocialFi Marketplace for Creator Fan Passes

CreatorX is a Web3-powered SocialFi platform that transforms creator engagement into a tradeable digital asset. The platform enables fans to purchase dynamic Fan Passes whose value is influenced by creator growth, audience engagement, and AI-driven sentiment analysis.

By combining blockchain infrastructure, machine learning, and real-time social media analytics, CreatorX creates an ecosystem where creators unlock new funding opportunities while fans actively participate in the creator economy.

Own the Community. Support the Creator. Grow Together.



Vision

CreatorX aims to redefine the relationship between creators and their communities by turning audience engagement into measurable value. Through AI-powered analytics and decentralized infrastructure, the platform enables transparent monetization, stronger community participation, and sustainable creator growth.



Problem Statement

Traditional creator monetization primarily depends on advertising revenue, sponsorships, and platform-controlled payouts. These models often provide delayed earnings and limited opportunities for fans to participate in a creator’s success.

CreatorX introduces a decentralized ecosystem where:

* Creators gain direct access to community-driven funding.
* Fans become active stakeholders in creator growth.
* Audience engagement directly impacts Fan Pass valuation.
* AI-generated insights drive dynamic pricing decisions.



Key Features

Dynamic Fan Passes

* ERC-1155 based creator tokens
* One Fan Pass collection per creator
* Fully tradable on-chain assets
* Dynamic supply through mint and burn mechanisms

AI-Powered Valuation

* Real-time sentiment analysis
* Audience Health Score generation
* Hype Factor computation
* Engagement-based valuation adjustments

Automated Liquidity

* Bonding Curve Automated Market Maker (AMM)
* Instant buy and sell functionality
* No dependency on external buyers or sellers

Creator Monetization

* Immediate treasury allocation
* Automated revenue distribution
* Transparent on-chain accounting

Analytics Dashboard

* Creator performance metrics
* Audience growth tracking
* Sentiment visualization
* Token price history
* Trading analytics



How CreatorX Works

Step 1: Creator Registration

Creators connect their wallet and verify their social media accounts.

Information collected:

* Wallet Address
* Creator Profile
* Social Media Metrics
* Audience Statistics

Step 2: Data Collection Pipeline

The backend continuously fetches creator performance metrics from supported social platforms.

Tracked Metrics:

* Subscribers
* Followers
* Views
* Likes
* Comments
* Engagement Rate
* Growth Velocity

Step 3: AI Sentiment Analysis

Recent audience comments are analyzed using Natural Language Processing models.

Outputs:

* Positive Sentiment
* Negative Sentiment
* Neutral Sentiment
* Audience Health Score
* Hype Factor

Step 4: Dynamic Pricing

Creator performance and audience sentiment influence Fan Pass pricing through a bonding curve.

Step 5: Trading

Fans can buy and sell Fan Passes directly through the protocol smart contract.



Pricing Formula

Price = k × √(CurrentSupply) × AISentimentModifier

Where:

* k = Curve Constant
* CurrentSupply = Current Token Supply
* AISentimentModifier = Audience Health Score

As creator demand increases and audience sentiment improves, Fan Pass prices move higher along the bonding curve.



System Architecture

                Frontend (Next.js)
                         │
                         ▼
                  FastAPI Backend
                         │
        ┌────────────────┼────────────────┐
        │                │                │
        ▼                ▼                ▼
   YouTube API     Instagram API     PostgreSQL
        │
        ▼
  AI Sentiment Engine
        │
        ▼
   Audience Health Score
        │
        ▼
     Pricing Oracle
        │
        ▼
 Solidity Smart Contracts
        │
        ▼
    Sepolia Blockchain



Technology Stack

Frontend

* Next.js
* React
* Tailwind CSS
* Recharts
* Wagmi
* RainbowKit

Backend

* FastAPI
* PostgreSQL
* Redis
* Celery
* Web3.py

AI / Machine Learning

* Hugging Face Transformers
* DistilBERT
* RoBERTa
* OpenAI API
* Sentiment Analysis Pipeline

Blockchain

* Solidity
* OpenZeppelin
* ERC-1155
* Hardhat
* Foundry
* Sepolia Testnet



AI Pipeline

Data Ingestion

The backend periodically collects:

* Recent Comments
* Subscriber Growth
* Engagement Metrics
* Audience Activity

Sentiment Processing

Collected comments are analyzed using transformer-based NLP models to classify sentiment.

Audience Health Score

The sentiment results are aggregated into a normalized score representing community momentum.

Oracle Updates

The score is transmitted to the pricing engine and influences Fan Pass valuation.

⸻

Smart Contract Components

Fan Pass Contract

Responsible for:

* ERC-1155 token issuance
* Minting
* Burning
* Ownership tracking

Bonding Curve Engine

Responsible for:

* Dynamic price discovery
* Supply management
* Liquidity calculations

Treasury Vault

Responsible for:

* Holding protocol liquidity
* Processing buy transactions
* Processing sell transactions

Revenue Distribution Module

Responsible for:

* Creator treasury allocation
* Platform treasury allocation
* Automated settlement

⸻

Revenue Distribution

Recipient	Allocation
Creator Treasury	40% – 70%
Platform Treasury	30% – 60%

Revenue allocation is executed automatically through smart contracts.



Utility Unlocks

Fan Pass holders may unlock:

* Exclusive Content
* VIP Community Access
* Merchandise Discounts
* Creator Events
* Early Access Releases
* Governance Participation



Future Scope

* Multi-platform creator support
* Cross-chain deployment
* Advanced AI forecasting models
* NFT reward integrations
* Creator reputation scoring
* Decentralized governance
* Personalized fan experiences

⸻

Team Structure

Blockchain Engineer

* Smart Contract Development
* Bonding Curve Logic
* Revenue Distribution

Backend Engineer

* APIs
* Data Pipelines
* Database Management
* Oracle Services

AI/ML Engineer

* Sentiment Analysis
* Audience Health Score Generation
* Hype Prediction Models

Frontend Engineer

* Dashboard Development
* Wallet Integration
* Trading Interface
* Analytics Visualization

⸻

Mission

CreatorX empowers creators with decentralized monetization tools while enabling communities to actively participate in creator growth through transparent, AI-powered, blockchain-backed digital assets.
