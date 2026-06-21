"""Seed the DB with the creator token contracts already deployed on Base Sepolia.

Run from socialfi-backend/:  .venv/bin/python testing/seed_creators.py
"""
import asyncio
import sys
import os

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from sqlalchemy.future import select
from app.db.session import AsyncSessionLocal
from app.db.models import Creator
from app.config import factory_contract
from app.services.web3_service import Web3Service

# (display_name, youtube_channel_id, tier) by deployed price; tier 0 Micro / 1 Mid / 2 Star
NAMES = [
    ("TechWithTim", "UC4JX40jDee_tINbkjycV4Sg"),
    ("Fireship", "UCsBjURrPoezykLs9EqgamOA"),
    ("MrBeast", "UCX6OQ3DkcsbYNE6H8uQQuVA"),
]


def tier_for(price_micro: int) -> int:
    usd = price_micro / 1e6
    if usd >= 5:
        return 2
    if usd >= 1.5:
        return 1
    return 0


async def main():
    count = factory_contract.functions.getCreatorCount().call()
    deployed = []
    for i in range(count):
        addr = factory_contract.functions.getCreatorContract(i).call()
        if int(addr, 16) != 0:
            deployed.append(addr)
    print(f"On-chain creator tokens: {deployed}")

    inserted = 0
    async with AsyncSessionLocal() as db:
        for idx, addr in enumerate(deployed):
            exists = await db.execute(select(Creator).where(Creator.token_contract == addr))
            if exists.scalars().first():
                print(f"  skip (already seeded): {addr}")
                continue

            c = Web3Service.get_creator_contract(addr)
            price = c.functions.getCurrentPrice().call()
            tier = tier_for(price)
            name, yt = NAMES[idx % len(NAMES)]

            creator = Creator(
                google_id=f"seed_google_{idx}",
                youtube_channel_id=yt,
                display_name=name,
                wallet_address=f"0x{(idx + 1):040x}",
                token_contract=addr,
                tier=tier,
                base_price_usdc=price / 1e6,
                k_value=1,
                subscriber_count=[120_000, 2_500_000, 300_000_000][idx % 3],
            )
            db.add(creator)
            inserted += 1
            print(f"  + {name} (tier {tier}, ${price/1e6:.2f}) -> {addr}")
        await db.commit()

    print(f"Done. Inserted {inserted} creators.")


if __name__ == "__main__":
    asyncio.run(main())
