extends Node
## Belastungstest: Welt mehrfach laden, kurz fahren, verlassen. -- reload [Anzahl] [Seed]

var runner: Node


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var n := a[1].to_int() if a.size() > 1 else 8
	var sd := a[2].to_int() if a.size() > 2 else 1
	var main := Main.new()
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	for i in n:
		Game.new_game(sd + i)
		main.begin({})
		await main.world_ready
		print("   Welt %d geladen" % i)
		main.truck.in_gas = 0.8
		for j in 90:
			await get_tree().process_frame
		Game.save_game()
		main.leave()
		print("   Welt %d verlassen" % i)
		for j in 5:
			await get_tree().process_frame
	runner.check(true, "%d Welten nacheinander geladen" % n)
