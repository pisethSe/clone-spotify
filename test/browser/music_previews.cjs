// Live check with a disposable local server and network access to Apple.
const assert = require('node:assert/strict');
const {chromium} = require('playwright');
const songs = require('../../assets/catalog/music.json');
const output = process.env.CAPTURE;
async function run(){
  const browser = await chromium.launch({executablePath:process.env.CHROMIUM_PATH});
  const page = await browser.newPage({
    viewport:{width:393,height:852},isMobile:true,hasTouch:true,
  });
  page.setDefaultTimeout(15000);
  page.on('pageerror',e=>console.error(e.message));
  page.on('requestfailed',r=>{
    if(r.failure().errorText!=='net::ERR_ABORTED') console.warn(new URL(r.url()).host,r.failure().errorText);
  });
  page.on('console',m=>{
    if(m.type()==='error'||m.text().includes('Sidewave preview error')) console.error(m.text().slice(0,240));
  });
  const covers=new Set();
  page.on('response',r=> {
    if(r.ok() && r.url().includes('mzstatic.com/')) covers.add(r.url());
  });
  const capture = async name=>{
    await page.waitForTimeout(550);
    if(output) await page.screenshot({path:output+'/'+name+'.png'});
  };
  const tap = async name => {
    await page.getByRole('button',{name}).first().evaluate(el=>el.click());
    await page.waitForTimeout(350);
  };
  const playing = async (previous='')=>{
    await page.waitForFunction(old => {
      const a = window.testAudio;
      return a && a.currentSrc!==old && !a.paused && a.currentTime>0.05;
    },previous);
    const url=await page.evaluate(()=>window.testAudio.currentSrc);
    const song=songs.find(row=>row.preview===url);
    assert.ok(song);
    console.log('Playing',song.title,'by',song.artist);
    return song;
  };
  try{
    await page.addInitScript(()=>{
      localStorage.setItem('flutter.sidewave.profile.v1',JSON.stringify(JSON.stringify({onboarded:true})));
      // Capture outbound destinations without opening a streaming service.
      window.open=(url)=>{window.songLink=url;return null;};
      const play=HTMLMediaElement.prototype.play;
      HTMLMediaElement.prototype.play=function(){
        window.testAudio=this;
        return play.call(this);
      };
    });
    await page.goto('http://127.0.0.1:'+(process.env.PORT||8080)+'/#/home');
    await page.locator('flutter-view canvas').first().waitFor({timeout:40000});
    const place=page.locator('flt-semantics-placeholder');
    if(await place.count())await place.evaluate(e=>e.click());
    await page.getByRole('button',{name:/Shuffle picks/}).first().waitFor({state:'attached'});
    await page.waitForTimeout(1250);
    await capture('home');
    await tap(/Play Blinding Lights by The Weeknd/);
    const initial=await playing();
    assert.equal(initial.title,'Blinding Lights');
    await page.evaluate(()=>{window.testAudio.currentTime=window.testAudio.duration-0.25});
    const next=await playing(initial.preview);
    assert.equal(next.artist,'Justin Bieber');
    await capture('next');
    await page.evaluate(()=>{window.testAudio.currentTime=window.testAudio.duration-0.25});
    const third=await playing(next.preview);
    assert.equal(third.artist,'Cigarettes After Sex');
    await tap(/Shuffle picks/);
    const shuffled=await playing(third.preview);
    assert.notEqual(shuffled.artist,third.artist);
    await page.getByRole('button',{name:/Full song on Apple Music/}).first().waitFor({state:'attached'});
    await capture('shuffle');
    await tap(/Full song on Apple Music/);
    assert.equal(await page.evaluate(()=>window.songLink),shuffled.link);
    const items=await page.evaluate(()=>JSON.parse(JSON.parse(localStorage.getItem('flutter.sidewave.queueOrder.v1'))));
    assert.equal(new Set(items).size,60);
    assert.equal(items[0],shuffled.id);
    assert.ok(covers.has(songs[0].artwork)&&covers.has(songs[1].artwork));
    await page.evaluate(()=>window.history.back());
    await page.waitForTimeout(650);
    // Tap the shelf heading at this mobile viewport.
    await page.touchscreen.tap(76,90);
    await page.getByRole('button',{name:/Options for Apocalypse/}).first().waitFor({state:'attached'});
    await capture('rotation');
    await tap(/Options for Apocalypse/);
    await page.getByText('View artist',{exact:true}).first().waitFor({state:'attached'});
    await page.waitForTimeout(260);
    await page.touchscreen.tap(94,752);
    await page.getByRole('button',{name:/Open Apocalypse/}).first().waitFor({state:'attached'});
    await capture('artist');
    await tap(/Open Apocalypse/);
    await page.getByRole('button',{name:/Full song on Apple Music/}).first().waitFor({state:'attached'});
    await capture('release');
    await tap(/Full song on Apple Music/);
    assert.equal(await page.evaluate(()=>window.songLink),third.link);
    console.log('Verified queue, artwork, song links, rotation list, artist and release pages.');
  } catch(e){
    console.error('At',page.url(),await page.locator('flt-semantics').allTextContents().then(a=>a[0]?.slice(0,260)));
    await capture('error');
    throw e;
  } finally{
    await browser.close();
  }
}
run().catch(e=>{console.error(e);process.exitCode=1;});
