-- Prices, rewards and daily tasks. Change the numbers here to make the game easier or harder.
return {
    startMoney = 3000,
    cars = { 0, 10000, 12000, 6000, 4000, 5000, 15000, 25000, 45000, 70000 },   -- same order as Parts.cars
    paint = { 0, 1200, 1200, 1200 },                -- bought once for each car
    size = { 0, 1000, 1500 }, body = { 0, 500, 500, 900 }, neon = { 0, 1500, 1500, 1500, 1500, 2000, 2000 },
    upgrades = {
        engine = { 2000, 4500, 9000, 16000 },
        tires = { 1500, 3500, 7000, 12000 },
        brakes = { 1000, 2500, 5000, 9000 },
        turbo = { 2500, 5000, 9500, 17000 },
    },
    place = { 3500, 2400, 1700, 1200 },             -- prize money for 1st, 2nd, 3rd and everyone after that
    xp = { 300, 200, 150, 100 },
    level = { 0.7, 1, 1.6 },                        -- Easy, Medium and Hard pay this many times the prize
    lap = 250, record = 1500,                       -- each clean lap, and a new track record
    driftPerPoint = 0.1,                            -- $ for each drift point
    levelUp = 750,                                  -- times the new level
    login = 500,                                    -- times the days in a row, 7 at most
    -- Three of these are active each day.
    tasks = {
        { key = "race", text = "Finish 2 races", goal = 2, reward = 2500 },
        { key = "drift", text = "Score 4000 drift points", goal = 4000, reward = 2500 },
        { key = "podium", text = "Finish 2nd or better", goal = 1, reward = 3000 },
        { key = "laps", text = "Drive 8 laps", goal = 8, reward = 2000 },
        { key = "upgrade", text = "Buy an upgrade", goal = 1, reward = 1500 },
        { key = "turbo", text = "Use turbo 10 times", goal = 10, reward = 1500 },
    },
}
