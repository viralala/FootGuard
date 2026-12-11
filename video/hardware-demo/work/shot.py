import asyncio,os,sys
from playwright.async_api import async_playwright
async def main():
    ts=[float(x) for x in sys.argv[1].split(',')]
    async with async_playwright() as p:
        b=await p.chromium.launch(channel='chrome');pg=await b.new_page(viewport={"width":1920,"height":1080})
        errs=[];pg.on("pageerror",lambda e:errs.append(str(e)))
        await pg.goto("file://"+os.path.abspath("comp.html"));await pg.evaluate("window.__ready")
        for t in ts:
            await pg.evaluate(f"window.__seek({t})");await pg.wait_for_timeout(40)
            await pg.screenshot(path=f"work/f_{t:05.2f}.png")
        print(errs or "no errors");await b.close()
asyncio.run(main())
