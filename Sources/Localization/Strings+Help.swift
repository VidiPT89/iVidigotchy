import Foundation

extension Strings {

    static let howTo: [String: Pair] = [
        "howto.title": ("Como jogar", "How to play"),
        "howto.life.title": ("Ciclo de vida", "Life cycle"),
        "howto.life.body": ("Ovo, bebé, criança, adolescente, adulto e sénior. Cada fase dura mais do que a anterior e a simulação continua com a app fechada.",
                            "Egg, baby, child, teen, adult and senior. Each stage lasts longer than the last, and time keeps running while the app is closed."),
        "howto.needs.title": ("Necessidades", "Needs"),
        "howto.needs.body": ("Fome, felicidade, energia, higiene, saúde e disciplina descem com o tempo. Os anéis no topo mostram como estão.",
                             "Hunger, happiness, energy, hygiene, health and discipline drop over time. The rings at the top show how they're doing."),
        "howto.care.title": ("Cuidados", "Care"),
        "howto.care.body": ("Na cozinha há refeições, fruta e guloseimas (sem exagerar). Cada animal tem uma comida preferida. Limpa o cocó, dá banho na banheira, dá remédio quando estiver doente e apaga a luz quando adormecer, para dormir na cama.",
                            "The kitchen has meals, fruit and treats (in moderation), and every pet has a favourite food. Clean up poop, give baths in the tub, give medicine when it's sick and switch the lights off when it falls asleep, so it sleeps in its bed."),
        "howto.discipline.title": ("Disciplina", "Discipline"),
        "howto.discipline.body": ("Às vezes faz birra sem precisar de nada. Tens hora e meia para o educar. Educar sem razão deixa-o triste.",
                                  "Sometimes it throws a tantrum without needing anything. You have an hour and a half to teach it. Doing it for no reason makes it sad."),
        "howto.routine.title": ("Rotina", "Routine"),
        "howto.routine.body": ("Escolhe nas Definições as horas de deitar e de acordar. Se não puderes cuidar dele durante uns dias, liga o modo tranquilo.",
                               "Pick bedtime and wake-up time in Settings. If you can't look after it for a few days, turn on gentle mode."),
        "howto.daily.title": ("Objetivos e família", "Goals and family"),
        "howto.daily.body": ("Há três objetivos por dia, com moedas. Quando um animal se despede, o ovo seguinte herda as suas cores. No álbum vês as formas que te faltam.",
                             "There are three goals a day, paid in coins. When a pet says goodbye, the next egg inherits its colours. The album shows the forms you still have to find."),
        "howto.evolution.title": ("Evolução", "Evolution"),
        "howto.evolution.body": ("A forma adulta depende de como foi criado: erros de cuidado, disciplina, felicidade e até o peso. Há oito formas, duas delas raras.",
                                 "The adult form depends on how it was raised: care mistakes, discipline, happiness and even weight. There are eight forms, two of them rare."),
        "howto.coins.title": ("Moedas e casa", "Coins and home"),
        "howto.coins.body": ("Ganha moedas nos mini-jogos e compra chapéus, decoração e papéis de parede. Desliza para mudar de divisão: sala, cozinha, quarto, casa de banho e jardim.",
                             "Earn coins in the mini-games and buy hats, decor and wallpaper. Swipe to move between the living room, kitchen, bedroom, bathroom and garden."),
        "howto.gestures.title": ("Gestos", "Gestures"),
        "howto.gestures.body": ("Toca no animal para lhe fazer festas. Mantém o dedo para ver o cartão de estado. Ele segue o teu dedo com os olhos.",
                                "Tap your pet to cuddle it. Press and hold to see its status card. Its eyes follow your finger."),
    ]

    static let notifications: [String: Pair] = [
        "notif.hungry": ("%@ tem fome 🍙", "%@ is hungry 🍙"),
        "notif.hungry.body": ("A barriguinha está a dar horas. Que tal uma refeição?", "Its tummy is rumbling. Time for a meal?"),
        "notif.tantrum": ("%@ está a fazer birra", "%@ is throwing a tantrum"),
        "notif.tantrum.body": ("Educa-o agora, antes que se habitue.", "Teach it now, before it becomes a habit."),
        "notif.critical": ("%@ precisa mesmo de ti", "%@ really needs you"),
        "notif.critical.body": ("Está sem saúde nenhuma. Dá-lhe remédio e comida, ou terá de voltar para o seu planeta.",
                                "Its health has run out. Give it medicine and food, or it will have to go back to its planet."),
        "notif.bored": ("%@ está aborrecido", "%@ is bored"),
        "notif.bored.body": ("Brinca um bocadinho com ele.", "Play with it for a little while."),
        "notif.grown": ("%@ cresceu!", "%@ has grown!"),
        "notif.grown.body": ("Vem ver como está agora.", "Come and see how it looks now."),
        "notif.dirty": ("Há cocó para limpar", "There's poop to clean"),
        "notif.dirty.body": ("%@ precisa que limpes a sala.", "%@ needs you to tidy up."),
        "notif.sleepy": ("%@ adormeceu", "%@ fell asleep"),
        "notif.sleepy.body": ("Apaga a luz para dormir bem.", "Turn the lights off so it sleeps well."),
        "notif.sick": ("%@ está doente", "%@ is sick"),
        "notif.sick.body": ("Dá-lhe um remédio para recuperar.", "Give it some medicine to recover."),
    ]

    static let widget: [String: Pair] = [
        "widget.name": ("O meu animal", "My pet"),
        "widget.description": ("O teu animal e as necessidades num relance.", "Your pet and its needs at a glance."),
        "widget.noPet": ("Abre a app para chocar o ovo", "Open the app to hatch the egg"),
        "widget.gone": ("Um novo ovo espera por ti", "A new egg is waiting"),
    ]

    static let a11y: [String: Pair] = [
        "a11y.pet": ("%@, %@, %@", "%@, %@, %@"),
        "a11y.need": ("%@: %d por cento", "%@: %d percent"),
        "a11y.attention": ("Precisa de atenção", "Needs attention"),
        "a11y.coins": ("%d moedas", "%d coins"),
        "a11y.pooped": ("%@ fez cocó", "%@ pooped"),
        "a11y.fellAsleep": ("%@ adormeceu", "%@ fell asleep"),
        "a11y.wokeUp": ("%@ acordou", "%@ woke up"),
        "a11y.visualGame": ("Jogo visual: é preciso ver o ecrã para o jogar.", "Visual game: you need to see the screen to play it."),
        "a11y.locked": ("Por desbloquear", "Locked"),
        "a11y.unlocked": ("Desbloqueada", "Unlocked"),
        "a11y.change": ("%@: de %d para %d", "%@: from %d to %d"),
        "a11y.openWebsite": ("Abrir ividi.dev", "Open ividi.dev"),
        "a11y.openGitHub": ("Abrir o GitHub de VidiPT89", "Open VidiPT89 on GitHub"),
        "a11y.petHint": ("Toca para fazer festas. Mantém para ver o estado.", "Tap to cuddle. Press and hold for status."),
        "a11y.room": ("Divisão: %@", "Room: %@"),
        "a11y.buy": ("Comprar %@ por %d moedas", "Buy %@ for %d coins"),
        "a11y.poop": ("Cocó no chão", "Poop on the floor"),
        "a11y.skipSplash": ("Saltar apresentação", "Skip intro"),
    ]
}
