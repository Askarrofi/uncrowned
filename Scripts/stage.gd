extends Label

var stage = 0

func add_stage(amount):
	stage += amount
	$".".text = "STAGE " + str(stage)
