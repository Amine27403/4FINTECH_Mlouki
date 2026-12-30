package tn.esprit.backend;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import tn.esprit.backend.entity.Entreprise;
import tn.esprit.backend.repository.EntrepriseRepository;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
class EntrepriseApiTests {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private EntrepriseRepository repository;

    private Long id;

    @BeforeEach
    void setUp() {
        repository.deleteAll();
        Entreprise entreprise = new Entreprise();
        entreprise.setNom("Esprit");
        entreprise.setAdresse("Ariana");
        id = repository.save(entreprise).getId();
    }

    @Test
    void listeAccessibleSurLesDeuxUrls() throws Exception {
        for (String url : new String[]{"/entreprises", "/entreprise/all"}) {
            mockMvc.perform(get(url))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(1))
                    .andExpect(jsonPath("$[0].nom").value("Esprit"));
        }
    }

    @Test
    void ajouteUneEntreprise() throws Exception {
        mockMvc.perform(post("/entreprise/add")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"nom\":\"Talan\",\"adresse\":\"Tunis\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").isNumber())
                .andExpect(jsonPath("$.nom").value("Talan"));
    }

    @Test
    void modifieUneEntreprise() throws Exception {
        mockMvc.perform(put("/entreprise/update")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"id\":" + id + ",\"nom\":\"Esprit\",\"adresse\":\"Tunis\"}"))
                .andExpect(status().isOk());

        mockMvc.perform(get("/entreprise/get/" + id))
                .andExpect(jsonPath("$.adresse").value("Tunis"));
    }

    @Test
    void supprimeUneEntreprise() throws Exception {
        mockMvc.perform(delete("/entreprise/delete/" + id)).andExpect(status().isOk());

        mockMvc.perform(get("/entreprises"))
                .andExpect(jsonPath("$.length()").value(0));
    }
}
