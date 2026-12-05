//! HostileJeiPlugin for Sunrise's built-in recipe viewer.

use crate::{center, fab, gui::blit, models, models_data, sim, util::stack_of};
use ::jei::api::*;
use mod_api::{ClientHost, DrawContext, Identifier, ItemStack, ScreenView, Text};
use std::sync::Arc;

pub(crate) struct Plugin {
    sim_chamber: Option<ItemStack>,
    loot_fabricator: Option<ItemStack>,
    data_center: Option<ItemStack>,
}

impl Plugin {
    pub(crate) fn new(host: &dyn ClientHost) -> Self {
        Self {
            sim_chamber: stack_of(host, sim::BLOCK, 1),
            loot_fabricator: stack_of(host, fab::BLOCK, 1),
            data_center: stack_of(host, center::BLOCK, 1),
        }
    }
}

impl JeiPlugin for Plugin {
    fn plugin_uid(&self) -> String {
        "hostilenetworks:jei_plugin".into()
    }

    fn register_item_subtypes(&self, registration: &mut SubtypeRegistration<'_>) {
        for item in ["hostilenetworks:data_model", "hostilenetworks:prediction"] {
            registration.register_item_subtype(item, Arc::new(ModelSubtype));
        }
    }

    fn register_categories(&self, registration: &mut CategoryRegistration) {
        for (card, icon) in [
            (Card::Simulation, &self.sim_chamber),
            (Card::Fabrication, &self.loot_fabricator),
            (Card::Information, &self.data_center),
        ] {
            registration.add_category(Arc::new(Category {
                card,
                icon: icon.clone(),
            }));
        }
    }

    fn register_recipe_catalysts(&self, registration: &mut CatalystRegistration) {
        for (card, stack) in [
            (Card::Simulation, &self.sim_chamber),
            (Card::Fabrication, &self.loot_fabricator),
        ] {
            if let Some(stack) = stack {
                registration.add_item_catalyst(card.recipe_type(), stack.clone());
            }
        }
    }

    fn register_recipes(&self, host: &dyn ClientHost, registration: &mut RecipeRegistration) {
        let tiers: Arc<[(String, String, u32)]> = models_data::TIERS
            .iter()
            .filter(|tier| tier.can_sim)
            .map(|tier| {
                let name = host.text_string(&Text::translate(
                    format!("hostilenetworks.tier.{}", tier.name),
                    vec![],
                ));
                (name, percent(tier.accuracy), 0xFF00_0000 | tier.color)
            })
            .collect();
        for model in models::table(host).models.values() {
            let Some(prediction) =
                models::model_stack(host, "hostilenetworks:prediction", model, 1)
            else {
                continue;
            };
            let id = model.id().replace(':', "/");
            let (drop, count) = model.def.base_drop;
            if let (Some(data_model), Some(matrix), Some(base_drop)) = (
                models::model_stack(host, "hostilenetworks:data_model", model, 1),
                stack_of(host, model.input_item(), 1),
                stack_of(host, drop, count),
            ) {
                registration.add_recipe_with_id(
                    Card::Simulation.recipe_type(),
                    format!("hostilenetworks:sim_chamber/{id}"),
                    Simulation {
                        data_model,
                        matrix,
                        base_drop,
                        prediction: prediction.clone(),
                        tiers: tiers.clone(),
                    },
                );
            }
            for (index, &(drop, count)) in model.fab.iter().enumerate() {
                if let Some(output) = stack_of(host, drop, count) {
                    registration.add_recipe_with_id(
                        Card::Fabrication.recipe_type(),
                        format!("hostilenetworks:loot_fabricator/{id}/{index}"),
                        Fabrication {
                            prediction: prediction.clone(),
                            output,
                        },
                    );
                }
            }
        }
        for (item, paragraphs) in [
            (
                center::BLOCK,
                &[
                    "data_center.intro",
                    "data_center.shell",
                    "data_center.operation",
                    "data_center.io_port",
                ][..],
            ),
            (center::PORT, &["io_port.intro", "io_port.modes"][..]),
        ] {
            if let Some(stack) = stack_of(host, item, 1) {
                for (index, paragraph) in paragraphs.iter().enumerate() {
                    registration.add_recipe_with_id(
                        Card::Information.recipe_type(),
                        format!("{item}/information/{index}"),
                        Information {
                            stack: stack.clone(),
                            text: Text::translate(
                                format!("hostilenetworks.jei.{paragraph}"),
                                vec![],
                            ),
                        },
                    );
                }
            }
        }
    }

    fn register_gui_handlers(&self, registration: &mut GuiHandlerRegistration) {
        registration.add_gui_container_handler(sim::BLOCK, Arc::new(MachineAreas));
        registration.add_gui_container_handler(fab::BLOCK, Arc::new(MachineAreas));
        registration.add_gui_container_handler(center::BLOCK, Arc::new(MachineAreas));
    }
}

struct ModelSubtype;

impl SubtypeInterpreter for ModelSubtype {
    fn subtype_uid(&self, ingredient: &TypedIngredient, _context: UidContext) -> Option<String> {
        models::stored_id(ingredient.as_item()?)
    }
}

struct MachineAreas;

impl GuiContainerHandler for MachineAreas {
    fn extra_areas(&self, screen: &ScreenView<'_>) -> Vec<Rect2i> {
        let [x, y, _, _] = screen.rect;
        let at =
            |[dx, dy, width, height]: [f32; 4]| Rect2i::from_f32([x + dx, y + dy, width, height]);
        match screen.menu {
            Some(sim::BLOCK) => vec![at([-14.0, 0.0, 18.0, 18.0]), at([228.0, 0.0, 18.0, 38.0])],
            Some(fab::BLOCK) => {
                let mut areas = vec![at([-22.0, 0.0, 18.0, 18.0])];
                areas.extend(fab::picker_area().map(at));
                areas
            }
            Some(center::BLOCK) => vec![at([-22.0, 0.0, 18.0, 18.0])],
            _ => vec![],
        }
    }
}

struct Simulation {
    data_model: ItemStack,
    matrix: ItemStack,
    base_drop: ItemStack,
    prediction: ItemStack,
    tiers: Arc<[(String, String, u32)]>,
}

struct Fabrication {
    prediction: ItemStack,
    output: ItemStack,
}

struct Information {
    stack: ItemStack,
    text: Text,
}

#[derive(Clone, Copy)]
enum Card {
    Simulation,
    Fabrication,
    Information,
}

impl Card {
    fn recipe_type(self) -> RecipeTypeId {
        RecipeTypeId::new(match self {
            Self::Simulation => sim::BLOCK,
            Self::Fabrication => fab::BLOCK,
            Self::Information => "hostilenetworks:information",
        })
    }
}

struct Category {
    card: Card,
    icon: Option<ItemStack>,
}

impl RecipeCategory for Category {
    fn recipe_type(&self) -> RecipeTypeId {
        self.card.recipe_type()
    }

    fn icon(&self) -> Option<CategoryIcon> {
        self.icon
            .clone()
            .map(|stack| CategoryIcon::Ingredient(TypedIngredient::Item(stack)))
    }

    fn title(&self) -> Text {
        Text::translate(
            match self.card {
                Card::Simulation => "block.hostilenetworks.sim_chamber",
                Card::Fabrication => "block.hostilenetworks.loot_fabricator",
                Card::Information => "gui.jei.category.itemInformation",
            },
            vec![],
        )
    }

    fn width(&self) -> i32 {
        match self.card {
            Card::Simulation => 116,
            Card::Fabrication => 103,
            Card::Information => 176,
        }
    }

    fn height(&self) -> i32 {
        match self.card {
            Card::Simulation => 43,
            Card::Fabrication => 30,
            Card::Information => 100,
        }
    }

    fn set_recipe(
        &self,
        builder: &mut RecipeLayoutBuilder,
        recipe: &RegisteredRecipe,
        _: &FocusGroup,
    ) {
        match self.card {
            Card::Simulation => {
                let Some(r) = recipe.downcast_ref::<Simulation>() else {
                    return;
                };
                builder
                    .add_input_slot(4, 4)
                    .add_item_stack(r.data_model.clone())
                    .set_background(false);
                builder
                    .add_input_slot(28, 4)
                    .add_item_stack(r.matrix.clone())
                    .set_background(false);
                builder
                    .add_output_slot(96, 4)
                    .add_item_stack(r.base_drop.clone())
                    .set_background(false);
                builder
                    .add_output_slot(66, 26)
                    .add_item_stack(r.prediction.clone())
                    .set_background(false);
            }
            Card::Fabrication => {
                let Some(r) = recipe.downcast_ref::<Fabrication>() else {
                    return;
                };
                builder
                    .add_input_slot(9, 7)
                    .add_item_stack(r.prediction.clone())
                    .set_background(false);
                builder
                    .add_output_slot(79, 7)
                    .add_item_stack(r.output.clone())
                    .set_background(false);
            }
            Card::Information => {
                let Some(r) = recipe.downcast_ref::<Information>() else {
                    return;
                };
                builder
                    .add_output_slot(80, 2)
                    .add_item_stack(r.stack.clone());
            }
        }
    }

    fn draw(
        &self,
        recipe: &RegisteredRecipe,
        _: &[RecipeSlot],
        draw: &mut dyn DrawContext,
        origin: [f32; 2],
        _: [f32; 2],
        ticks: i32,
    ) {
        // One second per fill, as requested for the HNN cards.
        let progress = ticks.rem_euclid(20) as f32 / 20.0;
        match self.card {
            Card::Simulation => {
                const TEXTURE: &str = "hostilenetworks:gui/jei/sim_chamber";
                blit(draw, TEXTURE, origin, 0.0, 0.0, 0.0, 0.0, 116.0, 43.0);
                blit(
                    draw,
                    TEXTURE,
                    origin,
                    52.0,
                    9.0,
                    0.0,
                    43.0,
                    (35.0 * progress).floor(),
                    6.0,
                );
                if let Some(r) = recipe.downcast_ref::<Simulation>() {
                    // Java steps through the tiers that can simulate every 50 ticks.
                    let index = ticks.div_euclid(50).rem_euclid(r.tiers.len() as i32) as usize;
                    let (name, accuracy, color) = &r.tiers[index];
                    let y = origin[1] + 30.0;
                    let name_x = origin[0] + 33.0 - draw.text_width(name) / 2.0;
                    let accuracy_x = origin[0] + 114.0 - draw.text_width(accuracy);
                    draw.text(name, [name_x, y], *color, true);
                    draw.text(accuracy, [accuracy_x, y], 0xFFFF_FFFF, true);
                }
            }
            Card::Fabrication => {
                const TEXTURE: &str = "hostilenetworks:gui/jei/loot_fabricator";
                blit(draw, TEXTURE, origin, 0.0, 0.0, 0.0, 0.0, 103.0, 30.0);
                blit(
                    draw,
                    TEXTURE,
                    origin,
                    34.0,
                    12.0,
                    0.0,
                    30.0,
                    (36.0 * progress).floor(),
                    6.0,
                );
            }
            Card::Information => {
                let Some(r) = recipe.downcast_ref::<Information>() else {
                    return;
                };
                let Ok(lines) = draw.wrap_text(&r.text, (self.width() - 8) as f32) else {
                    return;
                };
                let Ok(font) = Identifier::parse("minecraft:default") else {
                    return;
                };
                for (index, line) in lines.iter().enumerate() {
                    let at = [origin[0] + 4.0, origin[1] + 24.0 + index as f32 * 9.0];
                    let _ = draw.text_with_font(&font, line, at, 0xFF404040, false);
                }
            }
        }
    }

    fn needs_recipe_border(&self) -> bool {
        matches!(self.card, Card::Information)
    }
}

fn percent(value: f32) -> String {
    let number = format!("{:.2}", f64::from(value) * 100.0);
    format!("{}%", number.trim_end_matches('0').trim_end_matches('.'))
}
