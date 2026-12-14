# Zen mode: what the research says calms us

*Written December 2026, when Zen mode was added to the Mac app ([pull request 16](https://github.com/bearhenson/nature-frames/pull/16)). How to use Zen mode is in the [README](../README.md#zen-mode).*

## The short version

There is good evidence that looking at nature and hearing nature sounds helps people recover from stress, and that some kinds of nature help more than others. The strongest, most repeated findings are about **water** in a scene, **greenery**, **natural sounds** (water and birdsong), and **slow rhythms** in sound (slow music, and breathing at about six breaths a minute). Some popular claims, such as a precise "calming" fractal number or 60 beats a minute being magic, are weaker than they sound. Zen mode leans on the strong findings and treats the weaker ones as gentle nudges.

One honest caveat up front: most studies are small and done in labs, and looking at a photo is not the same as being outside. Zen mode can help someone wind down; it is not a treatment.

## Pictures

**Nature scenes help stress recovery.** In the classic study, people who watched nature films after a stressful film recovered faster, both in how they felt and in body measures, than people who watched city scenes ([Ulrich et al., 1991](https://psych.utah.edu/_resources/documents/psych4130/Ulrich%20et%20al_1991.pdf)). A large recent replication confirmed that people *feel* better with nature, though one of the body measures (the skin's sweat response) did not replicate ([PsyPost coverage](https://www.psypost.org/a-classic-psychology-study-on-the-calming-effects-of-nature-just-got-a-massive-update/)). So: a reliable effect on mood, a less certain one on the body.

**Water is the strongest single ingredient.** Photos with water, natural or even in a city, were preferred more, felt better and were rated more restorative than matching photos without water, with large effects ([White et al., 2010, "Blue space"](https://researchportal.plymouth.ac.uk/en/publications/blue-space-the-importance-of-water-for-preference-affect-and-rest/)).

**Restful attention ("soft fascination").** Attention Restoration Theory says nature gently holds our attention without effort, letting focus recover. A review of 31 studies found some support, mainly on short memory and attention tasks, but with small samples and mixed results ([Ohly et al., 2016](https://www.tandfonline.com/doi/10.1080/10937404.2016.1196155)).

**Fractals: promising, not settled.** Nature is full of repeating, self-similar patterns (clouds, coastlines, trees). Richard Taylor's work finds people prefer patterns of medium complexity, and an early study suggested they reduce stress ([Taylor, 2021](https://mdpi.com/2071-1050/13/2/823)). Taylor himself calls the evidence on the body preliminary, so Zen mode doesn't try to measure fractals; it simply favours scenes that are naturally like this (forests, coastlines, mountains, mist).

**What Zen mode does with this:**
- Six calming categories: calm lake, misty forest, ocean shore, waterfall, green meadow and mountain valley. Four of the six feature water; the rest are greenery and wide views.
- It skips photos whose average colour is very dark or a loud red or magenta, using the colour Unsplash already sends with each photo, so it costs no extra requests.
- It slows the pace: at least 30 seconds a photo, a slow 4-second cross-fade, and a gentler drift.

## Sound

**Natural sounds are calming.** In a brain-scan study, nature sounds shifted the body toward "rest and digest" (more parasympathetic activity) compared with artificial sounds, and the people who started out most stressed benefited most ([Gould van Praag et al., 2017](https://pmc.ncbi.nlm.nih.gov/articles/PMC5366899)). Another study found that the skin's stress response recovered faster with nature sounds than with traffic noise ([Alvarsson et al., 2010](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC2872309/)).

**Water for calm, birds for stress.** A review and meta-analysis of 36 studies found that natural sounds improve health and mood and lower stress and annoyance. **Water sounds** did most for positive feelings and **birdsong** most for stress and annoyance ([Buxton et al., 2021](https://pubmed.ncbi.nlm.nih.gov/33753555/)).

**Slow beats slow us down.** Faster music raised breathing, heart rate and blood pressure; slow or meditative music lowered them, and a pause between pieces relaxed people even more. Tempo mattered more than the style of music or whether people liked it ([Bernardi et al., 2006](https://pmc.ncbi.nlm.nih.gov/articles/PMC1860846)). The often-quoted "exactly 60 bpm" is not from this study; it is a reasonable slow tempo, not a magic number.

**Six breaths a minute.** Breathing at about six breaths a minute (0.1 Hz) is the body's "resonance" pace, which boosts heart rate variability and is linked to less anxiety ([Zaccaro et al., 2018](https://pubmed.ncbi.nlm.nih.gov/29209423/); [Russo et al., 2017](https://pmc.ncbi.nlm.nih.gov/articles/PMC5709795)). Effects over weeks are less clear than in the moment.

**What Zen mode does with this:** three sounds, all made by the Mac as it plays.
- **Ocean waves** (the default): each wave rolls in about every 10 seconds, so six a minute, the resonance breathing pace.
- **Gentle rain**: a soft hush with light drops.
- **Soft tones**: a few slow notes, never more than one a second, over a low drone that swells at that same six-a-minute pace.

The volume fades in gently, fades out when the slideshow ends, and the sound stays quiet during the sleep hours.

## Why the sound is made on the Mac

**Birdsong** and **lo-fi beats** were added later at the owner's request: birdsong because the research above finds it the most helpful sound for stress, and lo-fi beats because many people relax or focus with it. The beat is kept slow (72 a minute), soft and without words, since slow, relaxing music can help people recover from stress (for example [Thoma et al., 2013](https://pubmed.ncbi.nlm.nih.gov/23940541/), where relaxing music helped the stress system recover; the effect is modest). Both are composed by the app, like the others.

No music or recordings are used, so there is nothing to license and no copyright risk: the app generates everything from noise and simple tones. It also means nothing is downloaded or streamed, and no Unsplash requests are spent. The code is `ZenSynth` in [`Sources/App/Zen.swift`](../Sources/App/Zen.swift). The [website](https://bearhenson.github.io/nature-frames-web/) has Zen mode too, with the same six searches and the same sounds made in the browser.

## Ideas for later

- **Recorded birdsong**: the app now makes its own birdsong (chirps, whistles and trills over a breeze), since the research says birdsong is the best sound for stress. A properly licensed public-domain (CC0) recording would sound more real, if the made-up birds ever sound too simple.
- **A gentle breathing guide**: a soft light that grows and shrinks six times a minute, for anyone who wants to breathe along.
