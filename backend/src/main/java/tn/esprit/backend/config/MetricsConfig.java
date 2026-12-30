package tn.esprit.backend.config;

import io.micrometer.core.instrument.Tag;
import io.micrometer.core.instrument.config.MeterFilter;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.List;

@Configuration
public class MetricsConfig {

    @Bean
    public MeterFilter commonTags(@Value("${HOSTNAME:local}") String hostname) {
        return MeterFilter.commonTags(List.of(Tag.of("pod", hostname)));
    }
}
